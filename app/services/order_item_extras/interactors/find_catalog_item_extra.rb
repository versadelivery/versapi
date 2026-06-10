module OrderItemExtras
  module Interactors
    class FindCatalogItemExtra
      include Interactor
      include SentryCapturable

      delegate :order_item, :extra_id, :catalog_item_id, to: :context

      def call
        context.catalog_item_extra = catalog_item_extra
      end

      private

      def catalog_item_extra
        result = find_catalog_item_extra

        if result.present?
          result
        else
          context.fail!(error: "Catalog item extra not found")
        end
      end

      def find_catalog_item_extra
        CatalogItemExtra.find_by(catalog_item_id: catalog_item_id, id: extra_id)
      end
    end
  end
end
