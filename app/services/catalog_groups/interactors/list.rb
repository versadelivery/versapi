module CatalogGroups
  module Interactors
    class List
      include Interactor
      include SentryCapturable

      delegate :shop, to: :context

      def call
        context.catalog_groups = find_catalog_groups
      rescue StandardError => e
        capture_and_fail!(e)
      end

      private

      def find_catalog_groups
        shop
          .catalog_groups
          .order(priority: :asc, created_at: :asc, id: :asc)
          .includes(catalog_items: :free_delivery_neighborhoods)
      end
    end
  end
end
