class BrevoDeliveryMethod
  ENDPOINT = "https://api.brevo.com/v3/smtp/email"

  def initialize(settings = {})
    @api_key = settings[:api_key].presence || ENV.fetch("BREVO_API_KEY")
    @from_email = settings[:from_email].presence || ENV.fetch("BREVO_FROM_EMAIL", "fgversadelivery@gmail.com")
    @from_name = settings[:from_name].presence || ENV.fetch("BREVO_FROM_NAME", "VersaDelivery")
  end

  def deliver!(mail)
    response = Faraday.post(ENDPOINT) do |request|
      request.headers["Accept"] = "application/json"
      request.headers["Content-Type"] = "application/json"
      request.headers["api-key"] = @api_key
      request.options.open_timeout = 5
      request.options.timeout = 15
      request.body = payload(mail).to_json
    end

    return response if response.success?

    raise "Brevo API email failed (#{response.status}): #{response.body}"
  end

  private

  def payload(mail)
    {
      sender: { email: @from_email, name: @from_name },
      to: mail.to.to_a.map { |email| { email: email } },
      cc: mail.cc.to_a.map { |email| { email: email } }.presence,
      bcc: mail.bcc.to_a.map { |email| { email: email } }.presence,
      replyTo: mail.reply_to.to_a.first && { email: mail.reply_to.to_a.first },
      subject: mail.subject,
      htmlContent: html_content(mail),
      textContent: text_content(mail)
    }.compact
  end

  def html_content(mail)
    part = mail.html_part || (mail.mime_type == "text/html" ? mail : nil)
    part&.decoded.to_s
  end

  def text_content(mail)
    part = mail.text_part || (mail.mime_type == "text/plain" ? mail : nil)
    part&.decoded.to_s
  end
end
