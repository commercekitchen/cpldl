# frozen_string_literal: true

class ApplicationController < ActionController::Base
  include ApplicationHelper
  include Pundit::Authorization
  include LocaleSetting

  before_action :current_organization
  before_action :set_cms_footer_pages
  before_action :set_cms_marketing_pages
  before_action :require_valid_profile

  helper_method :subdomain?
  helper_method :top_level_domain?
  helper_method :hide_language_links?
  helper_method :in_subdomain?

  after_action :verify_authorized, unless: -> { action_name == 'index' || skip_pundit? }
  after_action :verify_policy_scoped, if: -> { index_action_defined? }, unless: -> { skip_pundit? }

  rescue_from Pundit::NotAuthorizedError, with: :user_not_authorized

  def pundit_user
    current_user || GuestUser.new(organization: current_organization)
  end

  def require_valid_profile
    true # Skip for now
    # return if current_user&.phone_number_user?
    # if invalid_user_profile?(current_user) || missing_profile?(current_user)
    #   flash[:alert] = 'You must have a valid profile before you can continue:'
    #   redirect_to invalid_profile_path
    # end
  end

  def top_level_domain?
    current_organization.subdomain == 'www'
  end

  def subdomain?
    !['www', ''].include?(current_organization.subdomain)
  end

  def after_sign_in_path_for(user)
    if session[:oauth_request].present?
      oauth_request = session.delete(:oauth_request)
      # Devise's FailureApp stashes the same /oauth/authorize URL here when it bounced
      # the unauthenticated user to the login page; left uncleared it hijacks the user's
      # next unrelated login via stored_location_for in user_after_sign_in_path_for.
      session.delete(:user_return_to)

      params = {
        response_type: 'code',
        client_id:     oauth_request['client_id'],
        redirect_uri:  oauth_request['redirect_uri'],
        scope:         oauth_request['scope'],
        state:         oauth_request['state']
      }.compact

      "/oauth/authorize?#{URI.encode_www_form(params)}"
    elsif org_admin?(user)
      admin_after_sign_in_path_for(user)
    else
      user_after_sign_in_path_for(user)
    end
  end

  def user_audience_list
    list = ['All']
    if user_signed_in?
      list << 'Auth'
      list << 'Admin' if org_admin?(current_user)
    else
      list << 'Unauth'
    end
    list
  end

  def set_cms_footer_pages
    org_id = current_organization.id

    @footer_pages = CmsPage.where(pub_status: 'P', language: current_language, organization_id: org_id, audience: user_audience_list)
    @footer_links = FooterLink.where(organization_id: org_id, language: current_language)
  end

  def set_cms_marketing_pages
    @overview_page = CmsPage.find_by(title: 'Get DigitalLearn for Your Library')
    @customization_page = CmsPage.find_by(title: 'Pricing & Features')
    @portfolio_page = CmsPage.find_by(title: 'See Our Work In Action')
  end

  def first_time_login?
    current_user.present? && current_user.sign_in_count == 1 && 
    (current_user.phone_number_user? ||
    (current_user.profile.present? && current_user.profile.created_at.to_s == current_user.profile.updated_at.to_s))
  end

  def hide_language_links?
    return true if params[:controller] == 'courses' && params[:action] != 'index'
    return true if params[:controller] == 'lessons'
    return true if params[:controller].starts_with? 'static'

    false
  end

  def in_subdomain?(subdomain)
    current_organization.subdomain == subdomain
  end

  protected

  def enable_sidebar(sidebar = nil)
    @show_sidebar = true
    @sidebar = sidebar
  end

  private

  def admin_after_sign_in_path_for(user)
    if user.profile.nil?
      flash[:notice] = 'This is the first time you have logged in, please update your profile.'
      profile_or_account_path
    elsif invalid_user_profile?(user)
      profile_or_account_path
    elsif org_admin?(user)
      admin_dashboard_index_path
    else
      root_path
    end
  end

  def user_after_sign_in_path_for(user)
    if first_time_login?
      if current_user.phone_number_user?
        new_course_recommendation_survey_path
      else
        flash[:notice] = 'This is the first time you have logged in, please update your profile.'
        profile_or_account_path
      end
    elsif invalid_user_profile?(user)
      profile_or_account_path
    else
      stored_location_for(user) || root_path
    end
  end

  def profile_or_account_path
    current_organization.use_spa? ? '/account' : profile_path
  end

  def invalid_user_profile?(user)
    user.present? && user.profile.present? && !user.profile.valid?
  end

  def missing_profile?(user)
    user.present? && user.profile.nil?
  end

  def user_not_authorized
    flash[:alert] = 'You are not authorized to perform this action.'
    redirect_to(request.referer || root_path)
  end

  def skip_pundit?
    self.class.to_s.starts_with?('Ckeditor::')
  end

  def index_action_defined?
    action_name == 'index' && self.class.instance_methods(false).include?(:index)
  end
end
