module Users
  module Interactors
    class FindUser
      include Interactor
      include SentryCapturable

      delegate :params, to: :context

      def call
        raise "E-mail ou senha incorretos" if find_user.blank?
        context.user = find_user
      rescue StandardError => e
        capture_and_fail!(e)
      end

      private

      def find_user
        @find_user ||= User.find_by(email: params[:email])
      end
    end
  end
end
