# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Legacy learner URL redirects', type: :request do
  let(:organization) { create(:organization) }

  before { host! "#{organization.subdomain}.test.host" }

  context 'on a SPA subdomain' do
    before { organization.update!(use_spa: true) }

    {
      '/courses/intro-to-email/lessons/compose-and-send' => '/lessons/compose-and-send',
      '/courses/intro-to-email/lessons/compose-and-send/lesson_complete' => '/lessons/compose-and-send',
      '/courses/intro-to-email/lessons' => '/courses/intro-to-email',
      '/courses/intro-to-email/skills' => '/courses/intro-to-email',
      '/courses/intro-to-email/complete' => '/courses/intro-to-email/completed'
    }.each do |from, to|
      it "redirects #{from} to #{to}" do
        get from

        expect(response).to have_http_status(:moved_permanently)
        expect(URI(response.location).path).to eq(to)
      end
    end

    it 'does not redirect the certificate PDF download' do
      expect(Rails.application.routes.recognize_path(
        "http://#{organization.subdomain}.test.host/courses/intro-to-email/complete.pdf"
      )).to include(controller: 'course_completions', action: 'show', format: 'pdf')
    end

    it 'keeps the query string' do
      get '/courses/intro-to-email/lessons/compose-and-send?preview=true'

      expect(URI(response.location).request_uri).to eq('/lessons/compose-and-send?preview=true')
    end
  end

  context 'on a non-SPA subdomain' do
    it 'does not redirect nested lesson URLs' do
      expect(Rails.application.routes.recognize_path(
        "http://#{organization.subdomain}.test.host/courses/intro-to-email/lessons/compose-and-send"
      )).to include(controller: 'lessons', action: 'show')
    end
  end
end
