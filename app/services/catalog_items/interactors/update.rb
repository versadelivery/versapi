module CatalogItems
  module Interactors
    class Update
      include Interactor
      include SentryCapturable

      delegate :catalog_item, :params, to: :context

      def call
        context.catalog_item = update_catalog_item
      rescue ActiveRecord::RecordInvalid => e
        capture_and_fail!(e)
      end

      private

      def update_catalog_item
        catalog_item.update!(params)
        catalog_item.reload
      end
    end
  end
end
