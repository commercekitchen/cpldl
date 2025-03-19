# frozen_string_literal: true

require 'uri'

class Organization < ApplicationRecord
  include OrganizationSettings

  MAX_FOOTER_LOGO_SIZE = 2.megabytes
  FOOTER_LOGO_TYPES = %w[image/png image/x-png image/jpeg image/jpg].freeze
  MAX_HEADER_LOGO_SIZE = 2.megabytes
  HEADER_LOGO_TYPES = %w[image/png image/x-png image/jpeg image/jpg image/svg+xml].freeze

  resourcify

  store_attributes :preferences do
    footer_logo_file_name        String
    footer_logo_file_size        Integer
    footer_logo_link             String
    footer_logo_content_type     String
    user_survey_enabled          Boolean, default: false
    user_survey_link             String
    spanish_survey_link          String
    custom_certificate_enabled   Boolean, default: false
    phone_number_users_enabled   Boolean, default: false
    custom_recommendation_survey Boolean, default: false
    custom_topics                Boolean, default: false
    survey_required              Boolean, default: false
    deidentify_reports           Boolean, default: false
    trainer_reports_enabled      Boolean, default: false
    use_spa                      Boolean, default: false
    home_header_en               String
    home_subheader_en            String
    home_header_es               String
    home_subheader_es            String
    looker_studio_dashboard_url  String
    custom_footer_message_en     String
    custom_footer_message_es     String
    big_header_logo              Boolean, default: false
  end

  store_accessor :theme_data,
                 :primary_color,
                 :secondary_color,
                 :font_family,
                 :radius

  has_many :cms_pages, dependent: :destroy
  has_many :library_locations, dependent: :destroy
  has_many :programs, dependent: :destroy
  has_many :schools, dependent: :destroy
  has_many :courses, dependent: :destroy
  has_many :users, dependent: :destroy
  has_many :categories, dependent: :destroy
  has_many :partners, dependent: :destroy
  has_many :footer_links, dependent: :destroy

  has_many :lessons, through: :courses
  has_many :topics

  scope :using_lesson, ->(lesson_id) { includes(courses: :lessons).where(lessons: { parent_id: lesson_id }) }
  scope :using_course, ->(course_id) { includes(:courses).where(courses: { parent_id: course_id }) }
  scope :active, -> { where(active: true) }

  # Paperclip Legacy
  has_attached_file :footer_logo

  # ActiveStorage
  has_one_attached :footer_logo_file
  has_one_attached :logo
  validate :footer_logo_file_validation
  validate :logo_validation

  validates :name, presence: true, uniqueness: true
  validates :subdomain, presence: true, uniqueness: true

  HEX_COLOR_REGEX = /\A#(?:[0-9A-Fa-f]{3}|[0-9A-Fa-f]{6})\z/.freeze

  validates :footer_logo_link, url: { allow_blank: true }
  validates :primary_color, format: { with: HEX_COLOR_REGEX, message: 'must be a valid hex color (e.g. #FF0000)' }, allow_blank: true
  validates :secondary_color, format: { with: HEX_COLOR_REGEX, message: 'must be a valid hex color (e.g. #FF0000)' }, allow_blank: true
  before_validation :add_survey_url_protocols
  after_validation :clean_up_paperclip_errors

  validates :user_survey_link, presence: { if: :user_survey_enabled? }

  def user_count
    users.count
  end

  def admin_user_emails
    users.select { |u| u.has_role?(:admin, self) }.map(&:email)
  end

  def student_programs?
    programs.where(parent_type: :students_and_parents).present?
  end

  def authentication_key_field(admin = false)
    if library_card_login? && !admin
      :library_card_number
    elsif phone_number_users_enabled? && !admin
      :phone_number
    else
      :email
    end
  end

  def password_key_field(admin = false)
    if library_card_login? && !admin
      :library_card_pin
    else
      :password
    end
  end

  # https://github.com/thoughtbot/paperclip/commit/2aeb491fa79df886a39c35911603fad053a201c0
  def clean_up_paperclip_errors
    errors.delete(:footer_logo_content_type)
    errors.delete(:footer_logo_file_size)
  end

  def assignable_roles
    default_roles = %w[Admin User Trainer]

    if student_programs?
      default_roles + %w[Student Parent]
    else
      default_roles
    end
  end

  def training_site_link
    training_site_base = Rails.application.credentials[Rails.env.to_sym][:training_site_base]
    training_site_domain = Rails.application.credentials[Rails.env.to_sym][:training_site_domain]

    if use_subdomain_for_training_site
      if subdomain == 'att'
        # This is needed until we can transition the AT&T Subdomain to att.trainers instead of trainers.att
        [training_site_base, subdomain, training_site_domain].join('.')
      else
        uri = URI("#{training_site_base}.#{training_site_domain}")
        uri.host = "#{subdomain}.#{uri.host}"
        uri.to_s
      end
    else
      [training_site_base, training_site_domain].join('.')
    end
  end

  def survey_url(locale, user: nil)
    if locale == :es
      url = spanish_survey_link.blank? ? user_survey_link : spanish_survey_link
    else
      url = user_survey_link
    end

    if url.present? && user
      url %= { user_uuid: user.uuid }
    end

    url if url.present?
  end

  def self.pla
    find_by(subdomain: 'www')
  end

  def main_site?
    subdomain == 'www'
  end

  def theme
    theme_data || {}
  end

  def theme_primary_color
    primary_color.presence || '#003366'
  end

  def theme_secondary_color
    secondary_color.presence || '#0066CC'
  end

  def theme_font_family
    font_family.presence || 'Roboto, sans-serif'
  end

  def theme_radius
    radius.present? ? radius.to_i : 6
  end

  private

  def add_survey_url_protocols
    unless user_survey_link.blank? || user_survey_link[/\Ahttp:\/\//] || user_survey_link[/\Ahttps:\/\//]
      self.user_survey_link = "https://#{user_survey_link}"
    end

    unless spanish_survey_link.blank? || spanish_survey_link[/\Ahttp:\/\//] || spanish_survey_link[/\Ahttps:\/\//]
      self.spanish_survey_link = "https://#{spanish_survey_link}"
    end
  end

  def footer_logo_file_validation
    return unless respond_to?(:footer_logo_file)
    return unless footer_logo_file.attached?

    blob = footer_logo_file.blob

    if blob.byte_size > MAX_FOOTER_LOGO_SIZE
      errors.add(:footer_logo_file, 'must be smaller than 2MB')
    end

    unless FOOTER_LOGO_TYPES.include?(blob.content_type)
      errors.add(:footer_logo_file, 'should be png or jpeg format.')
    end
  end

  def logo_validation
    return unless logo.attached?

    blob = logo.blob

    if blob.byte_size > MAX_HEADER_LOGO_SIZE
      errors.add(:logo, 'must be smaller than 2MB')
    end

    unless HEADER_LOGO_TYPES.include?(blob.content_type)
      errors.add(:logo, 'should be png, jpeg, or svg format.')
    end
  end
end
