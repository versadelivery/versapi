module Users
  module Interactors
    class FindUserByEmail
      include Interactor
      include SentryCapturable

      delegate :params, to: :context

      def call
        email = params[:email]
        raise "E-mail é obrigatório" if email.blank?

        user = User.with_email(email).first

        # Não revelamos se o email existe ou não por segurança
        # mas internamente precisamos saber
        context.user = user
        context.user_exists = user.present?
      rescue StandardError => e
        capture_and_fail!(e)
      end
    end
  end
end
