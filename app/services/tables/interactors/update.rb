module Tables
  module Interactors
    class Update
      include Interactor
      include SentryCapturable

      delegate :shop, :table, :params, to: :context

      def call
        validate_ownership
        table.update!(params)
      rescue StandardError => e
        capture_and_fail!(e)
      end

      private

      def validate_ownership
        return if table.shop_id == shop.id
        context.fail!(error: "Não autorizado")
      end
    end
  end
end
