module CatalogGroups
  module Interactors
    class Update
      include Interactor
      include SentryCapturable

      delegate :shop, :group, :params, to: :context

      def call
        validate_ownership
        update_group
      rescue StandardError => e
        capture_and_fail!(e)
      end

      private

      def validate_ownership
        return if group.shop_id == shop.id
        context.fail!(error: "Não autorizado")
      end

      def update_group
        position = params[:priority].presence
        group.update!(params.except(:priority))
        group.move_to!(position) if position
      end
    end
  end
end
