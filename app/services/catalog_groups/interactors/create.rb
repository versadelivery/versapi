module CatalogGroups
  module Interactors
    class Create
      include Interactor
      include SentryCapturable

      delegate :shop, :params, to: :context

      def call
        context.catalog_group = create_catalog_group
      rescue ActiveRecord::RecordInvalid => e
        context.fail!(error: e.record.errors.full_messages.join(", "))
      rescue StandardError => e
        capture_and_fail!(e)
      end

      private

      def create_catalog_group
        shop.catalog_groups.create!(params)
      end
    end
  end
end
