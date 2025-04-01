module CatalogGroups
  module Interactors
    class List
      include Interactor

      delegate :shop, to: :context

      def call
        context.catalog_groups = find_catalog_groups
      rescue StandardError => e
        context.fail!(error: e.message)
      end

      private

      def find_catalog_groups
        shop
          .catalog_groups
          .order(priority: :asc)
          .includes(:catalog_items)
      end
    end
  end
end
