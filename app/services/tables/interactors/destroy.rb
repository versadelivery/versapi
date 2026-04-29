module Tables
  module Interactors
    class Destroy
      include Interactor
      include SentryCapturable

      delegate :shop, :table, to: :context

      def call
        validate_ownership
        table.destroy!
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
