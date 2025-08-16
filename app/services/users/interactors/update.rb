module Users
  module Interactors
    class Update
      include Interactor

      delegate :user_id, :params, to: :context

      def call
        context.user = update_user
      rescue StandardError => e
        context.fail!(error: e.message)
      end
    end

    private

    def update_user
      user.update!(params)
      user.reload
    end

    def user
      @user ||= User.find(user_id)
    end
  end
end