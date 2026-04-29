module CatalogGroups
  module Interactors
    class Reorder
      include Interactor
      include SentryCapturable

      delegate :shop, :ordered_ids, to: :context

      def call
        validate_ids!
        reorder_groups
      rescue StandardError => e
        capture_and_fail!(e)
      end

      private

      def validate_ids!
        existing_ids = shop.catalog_groups.where(id: ordered_ids).pluck(:id)
        missing = ordered_ids.map(&:to_i) - existing_ids
        context.fail!(error: "Some group IDs do not belong to this shop: #{missing.join(', ')}") if missing.any?
      end

      def reorder_groups
        ActiveRecord::Base.transaction do
          ordered_ids.each_with_index do |id, index|
            shop.catalog_groups.where(id: id).update_all(priority: ordered_ids.length - index)
          end
        end
      end
    end
  end
end
