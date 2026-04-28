module Users
  module Interactors
    class GenerateResetToken
      include Interactor
      include SentryCapturable

      delegate :user, to: :context

      def call
        raise "Usuário não encontrado" if user.blank?

        token = SecureRandom.urlsafe_base64(32)

        user.update!(
          reset_password_token: token,
          reset_password_sent_at: Time.current
        )

        context.token = token
      rescue ActiveRecord::RecordInvalid => e
        capture_and_fail!(e)
      rescue StandardError => e
        capture_and_fail!(e)
      end
    end
  end
end
