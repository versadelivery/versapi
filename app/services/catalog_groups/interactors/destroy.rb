module CatalogGroups
  module Interactors
    class Destroy
      include Interactor

      delegate :shop, :group, to: :context

      def call
        validate_ownership
        destroy_group
      rescue StandardError => e
        context.fail!(error: e.message)
      end

      private

      def validate_ownership
        return if group.shop_id == shop.id
        context.fail!(error: "Não autorizado")
      end

      def destroy_group
        group.destroy!
      end
    end
  end
end
