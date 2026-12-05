module OrderItemSteps
  module Interactors
    class FindStepOption
      include Interactor
      include SentryCapturable

      delegate :order_item, :step, :catalog_item_step, to: :context

      def call
        context.catalog_item_step_option = catalog_item_step_option
      end

      private

      def catalog_item_step_option
        result = find_catalog_item_step_option

        if result.present?
          result
        else
          context.fail!(error: "Opção de passo não encontrada, indisponível ou não pertence ao passo")
        end
      end

      def find_catalog_item_step_option
        CatalogItemStepOption.active.find_by(catalog_item_step_id: catalog_item_step.id, id: step[:catalog_item_step_option_id])
      end
    end
  end
end
