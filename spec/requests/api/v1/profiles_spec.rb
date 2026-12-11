# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Api::V1::Profiles', type: :request do
  let(:organization) { create(:organization, phone_number_users_enabled: true) }
  let(:user) { create(:phone_number_user, organization: organization, phone_number: '5551234567') }
  let(:profile_params) { { first_name: 'Pat', last_name: 'Lee', zip_code: '80202' } }

  before do
    host! "#{organization.subdomain}.test.host"
    sign_in user
  end

  def json
    JSON.parse(response.body)
  end

  context 'phone number user without a password' do
    it 'lets the email be edited with the profile' do
      get '/api/v1/profile'

      expect(json['emailEditableWithProfile']).to be true
    end

    it 'saves the email and profile together' do
      put '/api/v1/profile', params: { profile: profile_params.merge(email: 'learner@example.com') }

      expect(response).to have_http_status(:ok)
      expect(user.reload.email).to eq('learner@example.com')
      expect(user.profile.first_name).to eq('Pat')
    end

    it 'clears the email when blank' do
      user.update!(email: 'learner@example.com')

      put '/api/v1/profile', params: { profile: profile_params.merge(email: '') }

      expect(response).to have_http_status(:ok)
      expect(user.reload.email).to be_nil
    end

    it 'saves nothing when the email is invalid' do
      create(:user, email: 'taken@example.com')

      put '/api/v1/profile', params: { profile: profile_params.merge(email: 'taken@example.com') }

      expect(response).to have_http_status(:unprocessable_entity)
      expect(json['errors']).to include('Email has already been taken')
      expect(user.reload.email).to be_nil
      expect(user.profile&.first_name).not_to eq('Pat')
    end

    it 'saves nothing and reports every error when the profile is invalid' do
      put '/api/v1/profile', params: { profile: profile_params.merge(first_name: '', email: 'not-an-email') }

      expect(response).to have_http_status(:unprocessable_entity)
      expect(json['errors']).to include(a_string_starting_with('Email'))
      expect(json['errors']).to include(a_string_starting_with('First name'))
      expect(user.reload.email).to be_nil
    end

    it 'leaves the email alone when it is not sent' do
      user.update!(email: 'learner@example.com')

      put '/api/v1/profile', params: { profile: profile_params }

      expect(response).to have_http_status(:ok)
      expect(user.reload.email).to eq('learner@example.com')
    end
  end

  context 'phone number user with a password' do
    before do
      user.update!(email: 'learner@example.com', password: 'Secure-password-1', password_confirmation: 'Secure-password-1')
      sign_in user
    end

    it 'keeps the email separate from the profile' do
      get '/api/v1/profile'
      expect(json['emailEditableWithProfile']).to be false

      put '/api/v1/profile', params: { profile: profile_params.merge(email: 'other@example.com') }

      expect(response).to have_http_status(:ok)
      expect(user.reload.email).to eq('learner@example.com')
    end
  end
end
