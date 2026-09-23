module OrderItems
  module Interactors
    class CreateSteps
      include Interactor
      include SentryCapturable

      delegate :order_item, :item, :catalog_item, to: :context

      def call
        validate_required_steps!
        context.order_item_steps = create_order_item_steps if item[:steps].present?
      end

      private

      def validate_required_steps!
        provided_step_ids = Array(item[:steps]).map { |step| step[:catalog_item_step_id].to_s }

        missing_step = catalog_item.catalog_item_steps.where(required: true).find do |required_step|
          !provided_step_ids.include?(required_step.id.to_s)
        end

        return if missing_step.blank?

        context.fail!(error: "Selecione uma opção para a etapa obrigatória '#{missing_step.name}'")
      end

      def create_order_item_steps
        item[:steps].map do |step|
          OrderItemSteps::Organizers::Create.call(
            order_item: order_item,
            step: step,
            catalog_item: catalog_item
          )
        end
      end
    end
  end
end
