module CatalogItems
  module Interactors
    class Create
      include Interactor

      delegate :params, to: :context

      def call
        context.catalog_item = create_catalog_item
      rescue ActiveRecord::RecordInvalid => e
        context.fail!(error: e.message)
      end

      private

      def create_catalog_item
        CatalogItem.create!(params)
      end
    end
  end
end
