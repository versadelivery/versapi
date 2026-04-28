module Tables
  module Interactors
    class List
      include Interactor
      include SentryCapturable

      delegate :shop, to: :context

      def call
        context.tables = shop.tables.ordered
      rescue StandardError => e
        capture_and_fail!(e)
      end
    end
  end
end
