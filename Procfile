web: bundle exec rails db:migrate && echo "=== DB migrated, starting Puma ===" && bundle exec puma -C config/puma.rb --debug
worker: bundle exec sidekiq
