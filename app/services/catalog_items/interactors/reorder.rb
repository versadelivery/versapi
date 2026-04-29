module CatalogItems
  module Interactors
    class Reorder
      include Interactor
      include SentryCapturable

      delegate :catalog_group_id, :ordered_ids, to: :context

      def call
        validate_ids!
        reorder_items
      rescue StandardError => e
        capture_and_fail!(e)
      end

      private

      def catalog_group
        @catalog_group ||= CatalogGroup.find(catalog_group_id)
      end

      def validate_ids!
        existing_ids = catalog_group.catalog_items.where(id: ordered_ids).pluck(:id)
        missing = ordered_ids.map(&:to_i) - existing_ids
        context.fail!(error: "Some item IDs do not belong to this group: #{missing.join(', ')}") if missing.any?
      end

      def reorder_items
        ActiveRecord::Base.transaction do
          ordered_ids.each_with_index do |id, index|
            catalog_group.catalog_items.where(id: id).update_all(priority: ordered_ids.length - index)
          end
        end
      end
    end
  end
end
