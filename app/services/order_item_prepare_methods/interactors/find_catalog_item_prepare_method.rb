module OrderItemPrepareMethods
  module Interactors
    class FindCatalogItemPrepareMethod
      include Interactor
      include SentryCapturable

      delegate :order_item, :prepare_method_id, :catalog_item_id, to: :context

      def call
        context.catalog_item_prepare_method = catalog_item_prepare_method
      end

      private

      def catalog_item_prepare_method
        result = find_catalog_item_prepare_method

        if result.present?
          result
        else
          context.fail!(error: "Método de preparo não encontrado ou não pertence ao item")
        end
      end

      def find_catalog_item_prepare_method
        CatalogItemPrepareMethod.find_by(catalog_item_id: catalog_item_id, id: prepare_method_id)
      end
    end
  end
end
