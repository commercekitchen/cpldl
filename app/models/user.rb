# frozen_string_literal: true

class User < ApplicationRecord
  require 'securerandom'
  include PgSearch::Model
  pg_search_scope :search_users, against: [:email],
                      associated_against: { profile: [:first_name],
                                              roles: [:name] },
                                              using: { tsearch: { prefix: true },
                                                    dmetaphone: { any_word: true },
                                                       trigram: { threshold: 0.1 } }

  devise :invitable, :database_authenticatable, :registerable,
         :recoverable, :rememberable, :trackable, :validatable
  rolify
  belongs_to :organization
  belongs_to :school, optional: true
  belongs_to :program_location, optional: true
  belongs_to :program, optional: true
  belongs_to :partner, optional: true

  # Doorkeeper oauth fields
  has_many :access_grants,
           class_name: 'Doorkeeper::AccessGrant',
           foreign_key: :resource_owner_id,
           dependent: :delete_all

  has_many :access_tokens,
           class_name: 'Doorkeeper::AccessToken',
           foreign_key: :resource_owner_id,
           dependent: :delete_all

  has_one :profile, inverse_of: :user, dependent: :destroy
  accepts_nested_attributes_for :profile
  validates_associated :profile, unless: :phone_number_user?

  has_many :course_progresses, dependent: :destroy

  # Encrypt library card pin for security
  attr_encrypted :library_card_pin, key: Rails.application.credentials[Rails.env.to_sym][:secret_key_base][0..31]

  # Save blank emails as NULL
  nilify_blanks only: [:email]

  before_validation :set_password_from_pin, if: :library_card_login?
  before_create :generate_uuid

  # Validate card number and pin for library card logins
  validates :library_card_number, uniqueness: { scope: :organization_id, if: :library_card_login? },
                                  format: { with: /\A[0-9]{7,}\z/, if: :library_card_login? }
  validates :library_card_pin, format: { with: /\A[0-9]{4}\z/, if: :library_card_login? }

  # Validate phone number if applicable
  validates :phone_number, uniqueness: { allow_blank: true }, format: { with: /\A\d{10}\z/ , if: :phone_number_user?, message: 'must be exactly 10 digits' }

  # Serialized hash of quiz responses
  serialize :quiz_responses_object

  # Expose some information from profile
  delegate :first_name,
           :last_name,
           :full_name,
           :library_location_name,
           :library_location_zipcode, to: :profile, allow_nil: true

  ### Devise overrides to allow library card and phone number login(s)
  attr_writer :login

  def login
    @login || (
      if self.organization.present? && library_card_login?
        self.library_card_number
      elsif phone_number_user?
        self.phone_number
      else
        self.email
      end
    )
  end

  def email_required?
    if library_card_login? || phone_number_user?
      false
    else
      super
    end
  end

  def email_changed?
    if library_card_login? || phone_number_user?
      false
    else
      super
    end
  end

  def password_required?
    if phone_number_user?
      # Phone number users don't need a password, but may set one (e.g. via
      # password reset once they've added an email). When they do, apply the
      # normal presence/confirmation validations.
      !password.nil? || !password_confirmation.nil?
    else
      super
    end
  end

  def self.find_for_database_authentication(warden_conditions)
    conditions = warden_conditions.dup
    conditions.map do |k, v|
      conditions[k] = v&.downcase&.strip
    end

    subdomain = conditions.delete(:subdomain).gsub(/\.|stage/, '')
    subdomain = 'www' if subdomain.blank?

    conditions[:organization_id] = Organization.find_by(subdomain: subdomain)&.id

    if (login = conditions.delete(:login))
      where(conditions.to_h).find_by(['library_card_number = :value OR email = :value', { value: login }])
    elsif conditions.key?(:library_card_number) || conditions.key?(:email)
      find_by(conditions.to_h)
    end
  end

  def valid_password?(password)
    # Library card login admins registered before Jun 5, 2019 use [email, password]
    # for authentication but their password is MD5 hexdigested.
    # As of Jun 5, 2019, we dont digest library card admin password because due to
    # issues with password reset and password update
    # Here's temporary solution to allow users with stale password access
    if organization.library_card_login? && admin?
      valid = Devise::Encryptor.compare(self.class, encrypted_password, md5_digest(password))
      return true if valid
    end

    # This is the main password validation
    generated_password = library_card_login? ? md5_digest(password) : password
    Devise::Encryptor.compare(self.class, encrypted_password, generated_password)
  end

  def library_card_login?
    organization.library_card_login? && !admin?
  end

  def phone_number_user?
    organization&.phone_number_users_enabled && !admin? && !trainer?
  end

  # Phone number users who haven't set a password edit their (optional) email
  # alongside their profile, rather than in a separate login information form.
  def email_editable_with_profile?
    phone_number_user? && phone_number.present? && encrypted_password.blank?
  end

  ###

  def organization_id_to_be_deleted
    roles.find_by(resource_type: 'Organization').resource_id
  end

  def tracking_course?(course_id)
    course_progresses.where(course_id: course_id, tracked: true).count.positive?
  end

  def completed_lesson_ids(course_id)
    progress = course_progresses.find_by(course_id: course_id)
    return [] if progress.blank?

    progress.completed_lessons.collect(&:id)
  end

  def completed_course_ids
    progress = course_progresses.where.not(completed_at: nil)
    return [] if progress.blank?

    progress.collect(&:course_id)
  end

  def current_roles
    roles.pluck(:name).uniq.join(', ')
  end

  def preferred_language
    language = profile.blank? ? nil : profile.language
    language.blank? ? 'English' : language.name
  end

  delegate :subdomain, to: :organization

  def admin?
    has_role?(:admin, organization)
  end

  def trainer?
    has_role?(:trainer, organization)
  end

  # The role under which this user may use admin reporting, or nil. Trainers
  # only get reporting at organizations that have opted in.
  def report_role
    return :admin if admin?
    return :trainer if trainer? && organization&.trainer_reports_enabled

    nil
  end

  # What the SPA admin area should offer: 'full' admin, 'reports' only, or nil.
  def admin_access
    return 'full' if admin?
    return 'reports' if report_role

    nil
  end

  def reportable_role?(org)
    return true if self.has_role?(:user, org) || self.has_role?(:parent, org) || self.has_role?(:student, org)

    false
  end

  private

  def set_password_from_pin
    return unless library_card_pin_changed?

    hashed_pin = md5_digest(library_card_pin)
    self.password = hashed_pin
    self.password_confirmation = hashed_pin
  end

  def md5_digest(password, limit = 10)
    Digest::MD5.hexdigest(password).first(limit)
  end

  def generate_uuid
    self.uuid = SecureRandom.uuid if self.uuid.blank?
  end
end
