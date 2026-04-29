source "https://rubygems.org"

gem "rails", "~> 8.0.1"
gem "pg", "~> 1.1"
gem "puma", ">= 5.0"
gem "bcrypt", "~> 3.1.7"
gem "tzinfo-data", platforms: %i[ windows jruby ]
gem "solid_cache"
gem "solid_queue"
gem "solid_cable"
gem "bootsnap", require: false
gem "kamal", require: false
gem "thruster", require: false
gem "interactor", "~> 3.0"
gem "jwt"
gem "dotenv"
gem "jsonapi-serializer"
gem "rack-cors"
gem "friendly_id", "~> 5.5.0"
gem "paranoia"
gem "redis"
gem "sidekiq", "~> 7.2"
gem "sidekiq-scheduler", "~> 5.0"
gem "faraday", "~> 2.9"
gem "audited", "~> 5.7"
gem "ahoy_matey"
gem "cpf_cnpj"
gem "sentry-ruby"
gem "sentry-rails"
gem "sentry-sidekiq"
gem "aws-sdk-s3", require: false
gem "image_processing", "~> 1.2"

group :test do
  gem "rspec-rails"
  gem "factory_bot_rails"
  gem "simplecov", require: false
  gem "ffaker"
  gem "shoulda-matchers"
end

group :development, :test do
  gem "byebug"
  gem "debug", platforms: %i[ mri windows ], require: "debug/prelude"
  gem "brakeman", require: false
  gem "rubocop-rails-omakase", require: false
end

group :development do
  gem "foreman"
  gem "letter_opener_web"
end
