require Rails.root.join("app/services/brevo_delivery_method")

ActionMailer::Base.add_delivery_method :brevo, BrevoDeliveryMethod
