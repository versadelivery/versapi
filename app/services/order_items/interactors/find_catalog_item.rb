module OrderItems
  module Interactors
    class FindCatalogItem
      include Interactor

      delegate :order, :item, :shop, to: :context

      def call
        context.catalog_item = catalog_item
        verify_shop_id
      rescue => e
        context.fail!(error: e.message)
      end

      private

      def catalog_item
        CatalogItem.find(item[:catalog_item_id])
      end

      def shop_id
        shop.id
      end

      def verify_shop_id
        return if shop_id_in_item == shop_id

        context.fail!(error: "Item não pertence a esta loja")
      end

      def shop_id_in_item
        context.catalog_item.catalog_group.shop_id
      end
    end
  end
end
