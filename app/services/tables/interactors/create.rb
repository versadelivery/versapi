module Tables
  module Interactors
    class Create
      include Interactor

      delegate :shop, :params, to: :context

      def call
        context.table = shop.tables.create!(params)
      rescue StandardError => e
        context.fail!(error: e.message)
      end
    end
  end
end
