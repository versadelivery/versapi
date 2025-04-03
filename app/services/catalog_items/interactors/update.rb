module CatalogItems
  module Interactors
    class Update
      include Interactor

      delegate :catalog_item, :params, to: :context

      def call
        context.catalog_item = update_catalog_item
      rescue ActiveRecord::RecordInvalid => e
        context.fail!(error: e.message)
      end

      private

      def update_catalog_item
        catalog_item.update!(params)
        catalog_item.reload
      end
    end
  end
end
