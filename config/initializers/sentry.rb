Sentry.init do |config|
  config.dsn = ENV.fetch("SENTRY_DSN", "https://a8873076cdd4dbfd4aacd9bd3fb71361@o4511299248979968.ingest.us.sentry.io/4511299250421760")
  config.breadcrumbs_logger = [ :active_support_logger, :http_logger ]
  config.send_default_pii = true

  config.traces_sample_rate = 0.2
  config.profiles_sample_rate = 0.2

  config.enabled_environments = %w[production staging]
end
