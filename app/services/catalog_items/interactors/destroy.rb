module CatalogItems
  module Interactors
    class Destroy
      include Interactor

      delegate :catalog_item, to: :context

      def call
        catalog_item.destroy
      rescue StandardError => e
        context.fail!(error: e.message)
      end
    end
  end
end
