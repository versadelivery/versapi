class UserMailer < ApplicationMailer
  def reset_password(user, token)
    @user = user
    @token = token
    @reset_url = "#{frontend_url}/reset-password?token=#{token}"

    mail(
      to: @user.email,
      subject: "Recuperação de senha - Versa Delivery"
    )
  end

  private

  def frontend_url
    ENV.fetch("FRONTEND_URL", "http://localhost:3000")
  end
end
