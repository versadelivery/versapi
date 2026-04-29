module OrderItemSteps
  module Interactors
    class FindStep
      include Interactor
      include SentryCapturable

      delegate :order_item, :step, :catalog_item, to: :context

      def call
        context.catalog_item_step = catalog_item_step
      end

      private

      def catalog_item_step
        result = find_catalog_item_step

        if result.present?
          result
        else
          context.fail!(error: "Passo não encontrado ou não pertence ao item")
        end
      end

      def find_catalog_item_step
        CatalogItemStep.find_by(catalog_item_id: catalog_item.id, id: step[:catalog_item_step_id])
      end
    end
  end
end
