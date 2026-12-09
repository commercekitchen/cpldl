# frozen_string_literal: true

require 'csv'

module Api
  module V1
    module Admin
      class UsersController < ::Api::V1::BaseController
        before_action :require_admin

        PER_PAGE = 25
        ALLOWED_ROLES = %w[user admin trainer].freeze
        STAFF_ROLES = %w[admin trainer].freeze

        def index
          users = filtered_users(params[:q])
          total = users.count('users.id')
          page  = [params.fetch(:page, 1).to_i, 1].max

          paginated = users
                        .order('users.created_at DESC')
                        .offset((page - 1) * PER_PAGE)
                        .limit(PER_PAGE)

          render json: {
            users: paginated.map { |u| user_payload(u) },
            meta: { total: total, page: page, perPage: PER_PAGE }
          }
        end

        def update_role
          user = current_organization.users.find(params[:id])
          authorize user, :update?

          new_role = params[:role].to_s.downcase
          unless ALLOWED_ROLES.include?(new_role)
            render status: :unprocessable_content, json: { message: 'Invalid role.' }
            return
          end

          if STAFF_ROLES.include?(new_role) && user.email.blank?
            render status: :unprocessable_content,
                   json: { errors: ["An email address is required before assigning the #{new_role} role."] }
            return
          end

          # Role changes are written immediately, so roll them back if the user fails validation
          saved = User.transaction do
            user.roles = []
            user.add_role(new_role.to_sym, current_organization)
            user.save || raise(ActiveRecord::Rollback)
          end

          if saved
            render json: { role: primary_role(user) }
          else
            render status: :unprocessable_content, json: { errors: user.errors.full_messages }
          end
        end

        def invite
          email = params[:email].to_s.strip
          role  = params[:role].to_s.downcase

          if email.blank?
            render status: :unprocessable_content, json: { message: 'Email is required.' }
            return
          end

          unless ALLOWED_ROLES.include?(role)
            render status: :unprocessable_content, json: { message: 'Invalid role.' }
            return
          end

          if current_organization.users.exists?(email: email)
            render status: :unprocessable_content, json: { message: 'A user with that email already exists.' }
            return
          end

          UserInvitationService.invite(
            email: email,
            organization: current_organization,
            role: role,
            inviter: current_user
          )

          render json: { message: 'Invitation sent.' }
        rescue StandardError => e
          render status: :unprocessable_content, json: { message: e.message }
        end

        def export
          users = policy_scope(User)
                    .includes(:profile, :roles, course_progresses: [:course])
                    .order('users.created_at DESC')

          csv_data = users_csv(users)

          response.headers['Content-Type']        = 'text/csv; charset=utf-8'
          response.headers['Content-Disposition'] = "attachment; filename=\"#{export_filename}\""
          render body: csv_data
        end

        private

        def require_admin
          unless current_user&.admin?
            render status: :forbidden, json: { message: 'You are not authorized to perform this action.' }
          end
        end

        def filtered_users(q)
          base = policy_scope(User).includes(:profile, :roles)
          return base if q.blank?

          term = "%#{ActiveRecord::Base.sanitize_sql_like(q)}%"
          conditions = ['users.email ILIKE :term', 'profiles.first_name ILIKE :term', 'profiles.last_name ILIKE :term']
          binds = { term: term }

          phone_digits = q.gsub(/\D/, '')
          if phone_numbers_enabled? && phone_digits.present?
            conditions << 'users.phone_number LIKE :phone'
            binds[:phone] = "%#{phone_digits}%"
          end

          base
            .joins('LEFT JOIN profiles ON profiles.user_id = users.id')
            .where(conditions.join(' OR '), binds)
            .distinct
        end

        def phone_numbers_enabled?
          current_organization.phone_number_users_enabled?
        end

        def user_payload(user)
          {
            id: user.id,
            firstName: user.first_name,
            lastName: user.last_name,
            email: user.email.presence,
            phoneNumber: phone_numbers_enabled? ? user.phone_number.presence : nil,
            role: primary_role(user),
            createdAt: user.created_at.strftime('%Y-%m-%d')
          }
        end

        def primary_role(user)
          return 'admin'   if user.admin?
          return 'trainer' if user.trainer?

          'user'
        end

        def users_csv(users)
          include_phone = phone_numbers_enabled?

          SafeCsv.generate do |csv|
            csv << [
              'First Name', 'Last Name', 'Email', *(['Phone Number'] if include_phone), 'Role',
              'Preferred Language', 'Registration Date',
              'Branch', 'Zip Code',
              'Courses In Progress', 'Courses Completed'
            ]

            users.each do |user|
              profile = user.profile
              csv << [
                profile&.first_name,
                profile&.last_name,
                user.email,
                *([user.phone_number] if include_phone),
                user.roles.map(&:name).map(&:capitalize).join(', '),
                user.preferred_language,
                user.created_at.in_time_zone('Central Time (US & Canada)').strftime('%m-%d-%Y'),
                profile&.library_location_name,
                profile&.try(:zip_code),
                user.course_progresses.select { |cp| cp.completed_at.nil? }.map { |cp| cp.course.title }.join(', '),
                user.course_progresses.reject { |cp| cp.completed_at.nil? }.map { |cp| cp.course.title }.join(', ')
              ]
            end
          end
        end

        def export_filename
          subdomain = current_organization.subdomain.to_s
          date      = Time.zone.now.strftime('%m-%d-%Y')
          "#{subdomain}_users_#{date}.csv"
        end
      end
    end
  end
end
