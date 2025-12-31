module Users
  module Interactors
    class FindUserByEmail
      include Interactor

      delegate :params, to: :context

      def call
        email = params[:email]
        raise "E-mail é obrigatório" if email.blank?

        user = User.find_by(email: email)

        # Não revelamos se o email existe ou não por segurança
        # mas internamente precisamos saber
        context.user = user
        context.user_exists = user.present?
      rescue StandardError => e
        context.fail!(error: e.message)
      end
    end
  end
end
