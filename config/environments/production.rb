require "active_support/core_ext/integer/time"

# Enable S3 for file uploads
require File.expand_path('../../s3_attachments', __FILE__)

Rails.application.configure do
  # Settings specified here will take precedence over those in config/application.rb.

  # Code is not reloaded between requests.
  config.enable_reloading = false

  # Eager load code on boot. This eager loads most of Rails and
  # your application in memory, allowing both threaded web servers
  # and those relying on copy on write to perform better.
  # Rake tasks automatically ignore this option for performance.
  config.eager_load = true

  # Full error reports are disabled and caching is turned on.
  config.consider_all_requests_local = false
  config.action_controller.perform_caching = true

  # Ensures that a master key has been made available in ENV["RAILS_MASTER_KEY"], config/master.key, or an environment
  # key such as config/credentials/production.key. This key is used to decrypt credentials (and other encrypted files).
  # config.require_master_key = true


  # Cache static files served from public/. Fingerprinted Vite/Sprockets assets
  # are upgraded to a 1-year immutable lifetime; everything else (preview
  # images, favicon, robots.txt) gets a week. Gzip responses (including the
  # SPA bundle) since nothing in front of Puma compresses them.
  static_cache_control = "public, max-age=#{1.week.to_i}"
  config.public_file_server.headers = { 'Cache-Control' => static_cache_control }
  require Rails.root.join('lib/fingerprinted_asset_caching')
  config.middleware.insert_before ActionDispatch::Static, FingerprintedAssetCaching,
                                  static_cache_control: static_cache_control
  config.middleware.insert_before FingerprintedAssetCaching, Rack::Deflater,
                                  include: %w[text/html text/css text/plain text/csv application/javascript
                                              text/javascript application/json image/svg+xml]

  # Attempt to read encrypted secrets from `config/secrets.yml.enc`.
  # Requires an encryption key in `ENV["RAILS_MASTER_KEY"]` or
  # `config/secrets.yml.key`.
  config.read_encrypted_secrets = true

  # Disable serving static files from `public/`, relying on NGINX/Apache to do so instead.
  config.public_file_server.enabled = true

  # Compress JavaScripts and CSS.
  config.assets.js_compressor = :terser
  config.assets.css_compressor = :sassc

  # Do not fallback to assets pipeline if a precompiled asset is missed.
  config.assets.compile = false

  # Enable serving of images, stylesheets, and JavaScripts from an asset server.
  # config.asset_host = "http://assets.example.com"

  # Specifies the header that your server uses for sending files.
  # config.action_dispatch.x_sendfile_header = "X-Sendfile" # for Apache
  # config.action_dispatch.x_sendfile_header = "X-Accel-Redirect" # for NGINX

  # Store uploaded files on the local file system (see config/storage.yml for options).
  config.active_storage.service = :local

  # Mount Action Cable outside main process or domain.
  # config.action_cable.mount_path = nil
  # config.action_cable.url = "wss://example.com/cable"
  # config.action_cable.allowed_request_origins = [ "http://example.com", /http:\/\/example.*/ ]

  # Assume all access to the app is happening through a SSL-terminating reverse proxy.
  # Can be used together with config.force_ssl for Strict-Transport-Security and secure cookies.
  # config.assume_ssl = true
  
  # Force all access to the app over SSL, use Strict-Transport-Security, and use secure cookies.
  config.force_ssl = true

  # Reject requests with a Host header outside our own domains (Rails 6's
  # config.hosts isn't available on 5.2, so this is the equivalent guard
  # against Host header injection / password-reset-link poisoning).
  require Rails.root.join('lib/host_authorization')
  config.middleware.insert_before 0, HostAuthorization, allowed_hosts: [
    'digitallearn.org',
    /\A(?:[a-z0-9](?:[a-z0-9-]*[a-z0-9])?\.)+digitallearn\.org\z/i
  ]

  # Use the lowest log level to ensure availability of diagnostic information
  # when problems arise.
  config.log_level = :debug

  # Prepend all log lines with the following tags.
  # config.log_tags = [ :request_id ]

  # Use a different cache store in production.
  # config.cache_store = :mem_cache_store

  # Use a real queuing backend for Active Job (and separate queues per environment)
  # config.active_job.queue_adapter     = :resque
  # config.active_job.queue_name_prefix = "cpl_digital_learn_#{Rails.env}"

  config.action_mailer.perform_caching = false

  config.action_mailer.default_url_options = { host: "digitallearn.org" }

  # Ignore bad email addresses and do not raise email delivery errors.
  # Set this to true and configure the email server for immediate delivery to raise delivery errors.
  # config.action_mailer.raise_delivery_errors = false

  config.action_mailer.raise_delivery_errors = true
  config.action_mailer.delivery_method = :smtp
  config.action_mailer.asset_host = "https://digitallearn.org"

  # Enable locale fallbacks for I18n (makes lookups for any locale fall back to
  # the I18n.default_locale when a translation cannot be found).
  config.i18n.fallbacks = true

  # Send deprecation notices to registered listeners.
  config.active_support.report_deprecations = true

  # Use default logging formatter so that PID and timestamp are not suppressed.
  config.log_formatter = ::Logger::Formatter.new

  # Use a different logger for distributed setups.
  # require 'syslog/logger'
  # config.logger = ActiveSupport::TaggedLogging.new(Syslog::Logger.new 'app-name')

  if ENV["RAILS_LOG_TO_STDOUT"].present?
    logger           = ActiveSupport::Logger.new(STDOUT)
    logger.formatter = config.log_formatter
    config.logger    = ActiveSupport::TaggedLogging.new(logger)
  end

  # Do not dump schema after migrations.
  config.active_record.dump_schema_after_migration = false


  # Enable DNS rebinding protection and other `Host` header attacks.
  # config.hosts = [
  #   "example.com",     # Allow requests from example.com
  #   /.*\.example\.com/ # Allow requests from subdomains like `www.example.com`
  # ]
  # Skip DNS rebinding protection for the default health check endpoint.
  # config.host_authorization = { exclude: ->(request) { request.path == "/up" } }

  config.cloudfront_host = 'd1j5ysqdewbwao.cloudfront.net'
  config.cloudfront_url = "https://#{config.cloudfront_host}"

  # Use cloudfront as s3 alias
  config.paperclip_defaults = config.paperclip_defaults.merge({
    url: ":s3_alias_url",
    s3_host_alias: config.cloudfront_host
  })

  ### S3 Storyline Configuration ###
  config.lesson_store = :s3
  config.zip_bucket_name = 'dl-prodapp-lessons-zipped'
  config.unzipped_lessons_bucket = 'dl-prodapp-lessons'

  config.storyline_paperclip_opts = {
    storage: :s3,
    path: 'storylines/:id/:basename.:extension',
    bucket: config.zip_bucket_name,
    s3_region: config.s3_region
  }

  config.active_storage.service = :amazon
end
