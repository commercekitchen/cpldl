# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Api::V1::Accounts', type: :request do
  let(:organization) { create(:organization, phone_number_users_enabled: true) }
  let(:user) { create(:phone_number_user, organization: organization, phone_number: '5551234567') }

  before do
    host! "#{organization.subdomain}.test.host"
    sign_in user
  end

  def json
    JSON.parse(response.body)
  end

  context 'phone number user' do
    it 'adds an email' do
      put '/api/v1/account', params: { account: { email: 'learner@example.com', password: '', password_confirmation: '' } }

      expect(response).to have_http_status(:ok)
      expect(json.dig('account', 'email')).to eq('learner@example.com')
      expect(user.reload.email).to eq('learner@example.com')
      expect(user.encrypted_password).to be_blank
    end

    it 'rejects an email already in use' do
      create(:user, email: 'taken@example.com')

      put '/api/v1/account', params: { account: { email: 'taken@example.com', password: '', password_confirmation: '' } }

      expect(response).to have_http_status(:unprocessable_entity)
      expect(json['errors']).to include('Email has already been taken')
      expect(user.reload.email).to be_nil
    end

    it 'rejects an invalid email' do
      put '/api/v1/account', params: { account: { email: 'not-an-email', password: '', password_confirmation: '' } }

      expect(response).to have_http_status(:unprocessable_entity)
      expect(user.reload.email).to be_nil
    end

    it 'can sign in with email and password after setting a password' do
      user.update!(email: 'learner@example.com', password: 'Secure-password-1', password_confirmation: 'Secure-password-1')
      sign_out user

      post '/api/v1/session', params: { email: 'learner@example.com', password: 'Secure-password-1' }

      expect(response).to have_http_status(:ok)
      expect(json['id']).to eq(user.id)
    end
  end
end
