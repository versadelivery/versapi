module Users
  module Interactors
    class AuthenticateUser
      include Interactor
      include SentryCapturable

      delegate :user, :params, to: :context

      def call
        raise "E-mail ou senha incorretos" if user.blank? || !user.app_access?
        raise "E-mail ou senha incorretos" unless authenticate_user
        context.user = user
      rescue StandardError => e
        capture_and_fail!(e)
      end

      private

      def authenticate_user
        @authenticate ||= user.authenticate(params[:password])
      end
    end
  end
end
