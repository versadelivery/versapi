module Users
  module Interactors
    class SendResetEmail
      include Interactor

      delegate :user, :token, to: :context

      def call
        raise "Usuário não encontrado" if user.blank?
        raise "Token não encontrado" if token.blank?

        UserMailer.reset_password(user, token).deliver_later
      rescue StandardError => e
        context.fail!(error: "Erro ao enviar e-mail: #{e.message}")
      end
    end
  end
end
