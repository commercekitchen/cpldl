# frozen_string_literal: true

require 'rails_helper'

RSpec.describe CourseCompletionPolicy, type: :policy do
  let(:organization) { FactoryBot.create(:organization) }
  let(:user) { FactoryBot.create(:user, organization: organization) }
  let(:other_user) { FactoryBot.create(:user, organization: organization) }
  let(:guest_user) { GuestUser.new(organization: organization) }

  subject { described_class }

  permissions :certificates? do
    it 'allows a user to download their own certificates' do
      expect(subject).to permit(user, user)
    end

    it "does not allow a user to download another user's certificates" do
      expect(subject).not_to permit(user, other_user)
    end

    it 'does not allow a guest user' do
      expect(subject).not_to permit(guest_user, guest_user)
    end
  end
end
