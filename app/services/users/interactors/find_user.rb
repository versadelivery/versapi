module Users
  module Interactors
    class FindUser
      include Interactor

      delegate :params, to: :context

      def call
        raise "E-mail ou senha incorretos" if find_user.blank?
        context.user = find_user
      rescue StandardError => e
        context.fail!(error: e.message)
      end

      private

      def find_user
        @find_user ||= User.find_by(email: params[:email])
      end
    end
  end
end
