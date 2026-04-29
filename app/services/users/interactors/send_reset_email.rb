module Users
  module Interactors
    class SendResetEmail
      include Interactor
      include SentryCapturable

      delegate :user, :token, to: :context

      def call
        raise "Usuário não encontrado" if user.blank?
        raise "Token não encontrado" if token.blank?

        UserMailer.reset_password(user, token).deliver_now
      rescue StandardError => e
        capture_and_fail!(e, message: "Erro ao enviar e-mail: #{e.message}")
      end
    end
  end
end
