module CatalogGroups
  module Interactors
    class Update
      include Interactor

      delegate :shop, :group, :params, to: :context

      def call
        validate_ownership
        update_group
      rescue StandardError => e
        context.fail!(error: e.message)
      end

      private

      def validate_ownership
        return if group.shop_id == shop.id
        context.fail!(error: "Não autorizado")
      end

      def update_group
        group.update!(params)
      end
    end
  end
end
