module Users
  module Interactors
    class AuthenticateUser
      include Interactor

      delegate :user, :params, to: :context

      def call
        raise "E-mail ou senha incorretos" if user.blank?
        raise "E-mail ou senha incorretos" unless authenticate_user
        context.user = user
      rescue StandardError => e
        context.fail!(error: e.message)
      end

      private

      def authenticate_user
        @authenticate ||= user.authenticate(params[:password])
      end
    end
  end
end
