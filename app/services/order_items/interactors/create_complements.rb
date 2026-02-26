module OrderItems
  module Interactors
    class CreateComplements
      include Interactor

      delegate :order_item, :item, to: :context

      def call
        return unless item[:selected_shared_complements_ids].present?

        item[:selected_shared_complements_ids].each do |option_id|
          order_item.order_item_complements.create!(
            catalog_complement_option_id: option_id
          )
        end
      rescue StandardError => e
        context.fail!(error: "Erro ao criar complementos: #{e.message}")
      end
    end
  end
end
