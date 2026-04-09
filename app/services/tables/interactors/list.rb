module Tables
  module Interactors
    class List
      include Interactor

      delegate :shop, to: :context

      def call
        context.tables = shop.tables.ordered
      rescue StandardError => e
        context.fail!(error: e.message)
      end
    end
  end
end
