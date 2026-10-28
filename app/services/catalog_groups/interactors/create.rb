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
        position = params[:priority].presence
        group = shop.catalog_groups.create!(params.except(:priority))
        # sem posicao informada, o grupo entra por ultimo
        group.move_to!(position || shop.catalog_groups.count)
        group
      end
    end
  end
end
