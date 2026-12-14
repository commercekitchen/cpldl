# frozen_string_literal: true

class ErrorsController < ApplicationController
  def error404
    skip_authorization
    skip_policy_scope
    render_error(:not_found, 'errors/error404')
  end

  def error500
    skip_authorization
    render_error(:internal_server_error, 'errors/error500')
  end

  private

  # SPA organizations get the SPA, which reads @server_error_status from a meta
  # tag (layouts/spa.html.erb) and shows its error page at the original URL.
  # Non-HTML requests (PDFs, zips, ...) just get the status code.
  def render_error(status, legacy_template)
    respond_to do |format|
      format.html do
        if spa_organization?
          @server_error_status = Rack::Utils.status_code(status)
          render 'spa/index', layout: 'spa', status: status
        else
          render legacy_template, status: status
        end
      end
      format.any { head status }
    end
  end

  # A 500 may come from the organization lookup itself; fall back to the
  # legacy page rather than raising again inside the exceptions app.
  def spa_organization?
    current_organization&.use_spa?
  rescue StandardError
    false
  end
end
