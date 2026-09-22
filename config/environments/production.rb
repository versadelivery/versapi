require "active_support/core_ext/integer/time"

Rails.application.configure do
  # Settings specified here will take precedence over those in config/application.rb.

  # Code is not reloaded between requests.
  config.enable_reloading = false

  # Eager load code on boot for better performance and memory savings (ignored by Rake tasks).
  config.eager_load = true

  # Full error reports are disabled.
  config.consider_all_requests_local = false

  # Cache assets for far-future expiry since they are all digest stamped.
  config.public_file_server.headers = { "cache-control" => "public, max-age=#{1.year.to_i}" }

  # Enable serving of images, stylesheets, and JavaScripts from an asset server.
  # config.asset_host = "http://assets.example.com"

  # Store uploaded files on the local file system (see config/storage.yml for options).
  config.active_storage.service = :cloudflare_r2

  # Assume all access to the app is happening through a SSL-terminating reverse proxy.
  config.assume_ssl = true

  # Force all access to the app over SSL, use Strict-Transport-Security, and use secure cookies.
  config.force_ssl = true

  # Skip http-to-https redirect for the default health check endpoint.
  # config.ssl_options = { redirect: { exclude: ->(request) { request.path == "/up" } } }

  # Log to STDOUT with the current request id as a default log tag.
  config.log_tags = [ :request_id ]
  config.logger   = ActiveSupport::TaggedLogging.logger(STDOUT)

  # Change to "debug" to log everything (including potentially personally-identifiable information!)
  config.log_level = ENV.fetch("RAILS_LOG_LEVEL", "info")

  # Prevent health checks from clogging up the logs.
  config.silence_healthcheck_path = "/up"

  # Don't log any deprecations.
  config.active_support.report_deprecations = false

  config.cache_store = :redis_cache_store, { url: ENV.fetch("REDIS_URL", "redis://localhost:6379/0") }

  config.active_job.queue_adapter = :sidekiq

  # Raise delivery errors in production to catch issues
  config.action_mailer.raise_delivery_errors = true

  # Serializers and background jobs need an absolute API URL for Active Storage.
  api_url = URI.parse(ENV.fetch("BASE_URL") { "https://#{ENV.fetch('RAILWAY_PUBLIC_DOMAIN', 'api.versadelivery.com.br')}" })
  Rails.application.routes.default_url_options = {
    host: api_url.host,
    protocol: api_url.scheme,
    port: api_url.port
  }

  # Set a complete, valid host for links generated in mailer templates.
  frontend_url = URI.parse(ENV.fetch("FRONTEND_URL", "https://versadelivery.com.br"))
  config.action_mailer.default_url_options = {
    host: frontend_url.host,
    protocol: frontend_url.scheme,
    port: frontend_url.port == frontend_url.default_port ? nil : frontend_url.port
  }.compact

  # Brevo SMTP configuration
  config.action_mailer.delivery_method = :smtp
  config.action_mailer.smtp_settings = {
    address: "smtp-relay.brevo.com",
    port: 587,
    domain: ENV.fetch("BREVO_SMTP_DOMAIN", "versadelivery.com.br"),
    user_name: ENV.fetch("BREVO_SMTP_USER"),
    password: ENV.fetch("BREVO_SMTP_KEY"),
    authentication: :plain,
    enable_starttls_auto: true,
    openssl_verify_mode: OpenSSL::SSL::VERIFY_PEER,
    open_timeout: 5,
    read_timeout: 5
  }

  # Enable locale fallbacks for I18n (makes lookups for any locale fall back to
  # the I18n.default_locale when a translation cannot be found).
  config.i18n.fallbacks = true

  # Do not dump schema after migrations.
  config.active_record.dump_schema_after_migration = false

  # Only use :id for inspections in production.
  config.active_record.attributes_for_inspect = [ :id ]

  config.hosts = [
    "versadelivery.com.br",
    "www.versadelivery.com.br",
    /.*\.railway\.app/
  ]
  config.host_authorization = { exclude: ->(request) { request.path == "/up" } }
end
