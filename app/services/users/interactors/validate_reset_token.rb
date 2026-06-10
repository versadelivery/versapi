module Users
  module Interactors
    class ValidateResetToken
      include Interactor
      include SentryCapturable

      TOKEN_EXPIRY_HOURS = 2

      delegate :params, to: :context

      def call
        token = params[:token]
        raise "Token é obrigatório" if token.blank?

        user = User.find_by(reset_password_token: token)
        raise "Token inválido ou expirado" if user.blank?
        raise "Token inválido ou expirado" if token_expired?(user)

        context.user = user
      rescue StandardError => e
        capture_and_fail!(e)
      end

      private

      def token_expired?(user)
        return true if user.reset_password_sent_at.blank?

        user.reset_password_sent_at < TOKEN_EXPIRY_HOURS.hours.ago
      end
    end
  end
end
