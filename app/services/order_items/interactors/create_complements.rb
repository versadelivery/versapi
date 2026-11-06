module OrderItems
  module Interactors
    class CreateComplements
      include Interactor
      include SentryCapturable

      delegate :order_item, :item, to: :context

      def call
        return unless item[:selected_shared_complements_ids].present?

        # só aceita opções de complemento que pertencem à loja do pedido
        options = CatalogComplementOption.joins(:catalog_complement_group)
                                         .where(catalog_complement_groups: { shop_id: order_item.order.shop_id })
                                         .where(id: item[:selected_shared_complements_ids])
        missing = item[:selected_shared_complements_ids].map(&:to_i) - options.pluck(:id)
        context.fail!(error: "Complemento inválido") if missing.any?

        options.each do |option|
          order_item.order_item_complements.create!(catalog_complement_option_id: option.id)
        end
      rescue StandardError => e
        capture_and_fail!(e, message: "Erro ao criar complementos: #{e.message}")
      end
    end
  end
end
