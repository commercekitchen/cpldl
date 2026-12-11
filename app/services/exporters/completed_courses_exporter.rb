# frozen_string_literal: true

require 'csv'

module Exporters
  class CompletedCoursesExporter
    def initialize(org, start_date: nil, end_date: nil)
      @start_date = start_date || Time.at(0)
      @end_date = end_date || Time.zone.now
      @org = org
      @course_lengths = {}
    end

    def stream_csv
      Enumerator.new do |yielder|
        yielder << SafeCsv.generate_line(column_headers)

        course_completions.find_in_batches(batch_size: 1000) do |batch|
          batch.each do |cc|
            yielder << SafeCsv.generate_line(course_progress_row(cc.user, cc))
          end
        end
      end
    end

    private

    def course_completions
      included_associations = [:roles]

      included_associations << :program if @org.accepts_programs?
      included_associations << :profile if @org.branches? || !@org.deidentify_reports
      included_associations << :school if @org.student_programs?

      CourseProgress
        .includes(:course, user: included_associations)
        .where.not(completed_at: nil)
        .where(completed_at: @start_date..@end_date)
        .where(users: { organization: @org })
        .where('roles.name IN (?)', %w[user parent student])
        .order('users.email', 'users.library_card_number')
    end

    # De-identified organizations get only the UUID. Otherwise the learner's
    # name, phone (phone number orgs only) and email, plus the login key when
    # it is none of those (library card number).
    def identity_fields
      @identity_fields ||=
        if @org.deidentify_reports
          [:uuid]
        else
          fields = %i[first_name last_name]
          fields << :phone_number if @org.phone_number_users_enabled?
          fields << :email
          fields << @org.authentication_key_field unless fields.include?(@org.authentication_key_field)
          fields
        end
    end

    def identity_header(field)
      case field
      when :first_name then 'First Name'
      when :last_name then 'Last Name'
      else User.human_attribute_name(field)
      end
    end

    def identity_value(user, field)
      case field
      when :first_name, :last_name then user.profile&.public_send(field)
      else user.public_send(field)
      end
    end

    def column_headers
      headers = identity_fields.map { |field| identity_header(field) }
      headers.push('Course', 'Course Completed At', 'Course Length (minutes)')
      headers << 'Program Name' if @org.accepts_programs?
      headers << 'Branch' if @org.branches?
      headers.concat(['School Type', 'School Name']) if @org.student_programs?
      headers
    end

    def course_progress_row(user, course_progress)
      values = identity_fields.map { |field| identity_value(user, field) }
      values.push(course_progress.course.title,
                  course_progress.completed_at.strftime('%m-%d-%Y'),
                  course_length_minutes(course_progress.course_id))
      values.concat(org_specific_values(user))
    end

    def org_specific_values(user)
      values = []
      values << (user.program&.program_name || '') if @org.accepts_programs?
      values << (user.library_location_name || '') if @org.branches?
      values.concat([user.school&.school_type&.titleize, user.school&.school_name]) if @org.student_programs?
      values
    end

    # Nominal course length: the sum of its lesson durations (stored in
    # seconds), one query per distinct course in the report.
    def course_length_minutes(course_id)
      @course_lengths[course_id] ||= begin
        seconds = Lesson.unscope(:order).where(course_id: course_id).sum(:duration)
        (seconds / 60.0).round
      end
    end
  end
end
