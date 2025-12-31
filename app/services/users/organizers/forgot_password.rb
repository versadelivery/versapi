module Users
  module Organizers
    class ForgotPassword
      include Interactor

      delegate :params, to: :context

      def call
        user = User.find_by(email: params[:email])
        return unless user

        token = SecureRandom.urlsafe_base64(32)

        user.update!(
          reset_password_token: token,
          reset_password_sent_at: Time.current
        )

        UserMailer.reset_password(user, token).deliver_later
      rescue StandardError => e
        Rails.logger.error("ForgotPassword error: #{e.message}")
        # Silently fail to not reveal if email exists
      end
    end
  end
end
