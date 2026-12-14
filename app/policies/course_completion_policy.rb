# frozen_string_literal: true

# The record is the user whose completion certificates are being requested.
class CourseCompletionPolicy < ApplicationPolicy
  def certificates?
    user.is_a?(User) && record == user
  end
end
