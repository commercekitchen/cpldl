# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Error pages', type: :request do
  let(:organization) { create(:organization) }

  before { host! "#{organization.subdomain}.test.host" }

  context 'on a SPA subdomain' do
    before { organization.update!(use_spa: true) }

    { '/404' => 404, '/500' => 500 }.each do |path, status|
      it "serves the SPA flagged with #{status} for #{path}" do
        get path

        expect(response).to have_http_status(status)
        expect(response.body).to include('<div id="root"></div>')
        expect(response.body).to include(%(<meta name="server-error-status" content="#{status}">))
        expect(response.body).to include('noindex')
      end

      it "returns only the #{status} status for non-HTML requests to #{path}" do
        get path, headers: { 'Accept' => 'application/pdf' }

        expect(response).to have_http_status(status)
        expect(response.body).to be_empty
      end
    end
  end

  context 'on a non-SPA subdomain' do
    it 'renders the legacy 500 page' do
      get '/500'

      expect(response).to have_http_status(:internal_server_error)
      expect(response.body).to include('Woops! Something went wrong here')
      expect(response.body).not_to include('server-error-status')
    end
  end
end
