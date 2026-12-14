# frozen_string_literal: true

class CourseCompletionsController < ApplicationController
  before_action :authenticate_user!, except: [:show]

  def index
    completed_ids = current_user.course_progresses.completed.collect(&:course_id)
    @courses = policy_scope(Course).where(id: completed_ids)

    enable_sidebar('shared/user/sidebar')

    respond_to do |format|
      format.html
      format.json { render json: @courses }
    end
  end

  def show
    @course = Course.friendly.find(params[:course_id])
    authorize @course

    respond_to do |format|
      format.html
      format.pdf do
        @completed_at = resolve_certificate_completed_at
        return head :forbidden unless @completed_at

        @pdf = render_certificate_pdf

        if current_user
          send_data(@pdf,
                    filename: "#{current_user.first_name || current_user.phone_number} #{@course.title} completion certificate.pdf",
                    type: 'application/pdf')
        else
          send_data(@pdf,
                    filename: "#{@course.title} completion certificate.pdf",
                    type: 'application/pdf')
        end
      end
    end
  end

  # Zips up a certificate for every course the user has completed - the same
  # set the SPA's Completed Courses page lists (Api::V1::CoursesController
  # scope=completed).
  def certificates
    authorize current_user, :certificates?, policy_class: CourseCompletionPolicy

    completed_ids = current_user.course_progresses.completed.pluck(:course_id)
    courses = policy_scope(Course).where(id: completed_ids, language: current_language, pub_status: %w[P C])
                                  .order(:title)
    return head :not_found if courses.empty?

    used_names = Hash.new(0)
    buffer = Zip::OutputStream.write_buffer do |zip|
      courses.each do |course|
        @course = course
        @completed_at = resolve_certificate_completed_at
        next unless @completed_at

        zip.put_next_entry(unique_certificate_filename(course, used_names))
        zip.write(render_certificate_pdf)
      end
    end

    send_data(buffer.string,
              filename: 'completion certificates.zip',
              type: 'application/zip')
  end

  private

  def render_certificate_pdf
    render_to_string pdf: 'file_name',
                     template: pdf_template_path,
                     layout: 'pdf.html.erb',
                     orientation: 'Landscape',
                     page_size: 'Letter',
                     show_as_html: params[:debug].present?
  end

  def unique_certificate_filename(course, used_names)
    base = "#{course.title} completion certificate".gsub(%r{[/\\:*?"<>|]}, '-').strip
    used_names[base] += 1
    suffix = used_names[base] > 1 ? " (#{used_names[base]})" : ''
    "#{base}#{suffix}.pdf"
  end

  def pdf_template_path
    if current_organization.custom_certificate_enabled?
      "course_completions/custom_certificates/#{current_organization.subdomain}.pdf.erb"
    else
      'course_completions/show.pdf.erb'
    end
  end

  # CourseProgress#completed_at is stamped as soon as every lesson is complete
  # (see LessonCompletion#update_course_progress), so this is normally already
  # set by the time a signed-in user gets here. The lesson_completions fallback
  # below exists for CourseProgress rows from before that fix - completed in
  # full, but never stamped because completion used to require the assessment
  # lesson specifically. A course_id with no matching progress at all
  # (bots/crawlers guessing course slugs) gets a 403 instead of a certificate.
  def resolve_certificate_completed_at
    return guest_session_completed_at unless current_user

    course_progress = current_user.course_progresses.find_by(course_id: @course.id)
    return course_progress.completed_at if course_progress&.completed_at.present?
    return nil unless course_progress&.all_lessons_completed?

    course_progress.lesson_completions.maximum(:created_at) || Time.zone.now
  end

  # Guests never get a CourseProgress row; their only record of progress is the
  # session-tracked lesson ids set in Api::V1::LessonsController#complete.
  def guest_session_completed_at
    return nil unless @course.all_lessons_completed?(session[:completed_lessons] || [])

    Time.zone.now
  end
end
