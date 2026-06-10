module CatalogItems
  module Interactors
    class Create
      include Interactor
      include SentryCapturable

      delegate :params, to: :context

      def call
        context.catalog_item = create_catalog_item
      rescue ActiveRecord::RecordInvalid => e
        capture_and_fail!(e)
      end

      private

      def create_catalog_item
        CatalogItem.create!(params)
      end
    end
  end
end
