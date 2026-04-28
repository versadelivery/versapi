module Users
  module Interactors
    class Update
      include Interactor
      include SentryCapturable

      delegate :user_id, :params, to: :context

      def call
        context.user = update_user
      rescue StandardError => e
        capture_and_fail!(e)
      end

      private

      def user
        @user ||= User.find(user_id)
      end

      def update_user
        return if user.blank?

        user.update!(params)
        user.reload
      end
    end
  end
end
