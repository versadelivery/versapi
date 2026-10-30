module CatalogGroups
  module Interactors
    class Destroy
      include Interactor
      include SentryCapturable

      delegate :shop, :group, to: :context

      def call
        validate_ownership
        destroy_group
      rescue StandardError => e
        capture_and_fail!(e)
      end

      private

      def validate_ownership
        return if group.shop_id == shop.id
        context.fail!(error: "Não autorizado")
      end

      def destroy_group
        group.destroy!
        CatalogGroup.compact!(shop)
      end
    end
  end
end
