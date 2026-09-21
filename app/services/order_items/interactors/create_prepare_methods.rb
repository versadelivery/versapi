module OrderItems
  module Interactors
    class CreatePrepareMethods
      include Interactor
      include SentryCapturable

      delegate :order_item, :item, :catalog_item, to: :context

      def call
        validate_selection_limit!
        context.order_item_prepare_methods = create_order_item_prepare_methods if item[:prepare_methods_ids].present?
      end

      private

      def validate_selection_limit!
        selected_ids = Array(item[:prepare_methods_ids]).map(&:to_s)
        return if selected_ids.empty? || catalog_item.prepare_methods_limit.blank?

        if selected_ids.uniq.length != selected_ids.length
          context.fail!(error: "Selecione cada modo de preparo apenas uma vez")
        end

        if selected_ids.length > catalog_item.prepare_methods_limit
          context.fail!(error: "Este item permite selecionar no máximo #{catalog_item.prepare_methods_limit} modo(s) de preparo")
        end
      end

      def create_order_item_prepare_methods
        item[:prepare_methods_ids].map do |prepare_method|
          result = OrderItemPrepareMethods::Organizers::Create.call(
            order_item: order_item,
            prepare_method_id: prepare_method,
            catalog_item_id: catalog_item.id
          )

          if result.success?
            result.order_item_prepare_method
          else
            context.fail!(error: result.error)
          end
        end
      end
    end
  end
end
