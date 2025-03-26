module Users
  module Interactors
    class FindUser
      include Interactor

      delegate :params, to: :context

      def call
        raise "User not found" if find_user.blank?
        context.user = find_user
      rescue StandardError => e
        context.fail!(error: e.message)
      end

      private

      def find_user
        @find_user ||= ShopUser.find_by(email: params[:email])
      end
    end
  end
end
