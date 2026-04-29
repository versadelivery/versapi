module Users
  module Interactors
    class UpdatePassword
      include Interactor
      include SentryCapturable

      delegate :user, :params, to: :context

      def call
        password = params[:password]
        password_confirmation = params[:password_confirmation]

        raise "Senha é obrigatória" if password.blank?
        raise "Confirmação de senha é obrigatória" if password_confirmation.blank?
        raise "As senhas não coincidem" if password != password_confirmation
        raise "A senha deve ter no mínimo 6 caracteres" if password.length < 6

        user.update!(
          password: password,
          reset_password_token: nil,
          reset_password_sent_at: nil
        )
      rescue ActiveRecord::RecordInvalid => e
        capture_and_fail!(e)
      rescue StandardError => e
        capture_and_fail!(e)
      end
    end
  end
end
