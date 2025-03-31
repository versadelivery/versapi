module CatalogItems
  module Interactors
    class Create
      include Interactor

      delegate :catalog_group, :params, to: :context

      def call
        context.catalog_item = create_catalog_item
      rescue ActiveRecord::RecordInvalid => e
        context.fail!(error: e.message)
      end

      private

      def create_catalog_item
        CatalogItem.create!(params.merge(catalog_group: catalog_group))
      end
    end
  end
end
