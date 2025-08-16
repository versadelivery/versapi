module Users
  module Interactors
    class Create
      include Interactor

      delegate :params, to: :context

      def call
        context.user = create_user
      rescue StandardError => e
        context.fail!(error: e.message)
      end
    end

    private

    def create_user
      User.create!(params)
    end
  end
end