class ApplicationMailer < ActionMailer::Base
  default from: -> { "#{ENV.fetch('BREVO_FROM_NAME', 'Versadelivery')} <#{ENV.fetch('BREVO_FROM_EMAIL', 'fgversadelivery@gmail.com')}>" }
  layout "mailer"
end
