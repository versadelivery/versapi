module ShopOrderFlowConfigs
  module Interactors
    class Update
      include Interactor
      include SentryCapturable

      delegate :params, :shop, to: :context

      def call
        validate_no_active_orders_in_removed_statuses!
        context.shop_order_flow_config = update_config
      rescue ActiveRecord::RecordInvalid => e
        capture_and_fail!(e)
      end

      private

      def update_config
        config = shop.shop_order_flow_config || shop.create_shop_order_flow_config!
        config.update!(params)
        config.reload
      end

      def validate_no_active_orders_in_removed_statuses!
        new_statuses = params[:statuses]
        return unless new_statuses.present?

        current_config = shop.shop_order_flow_config
        current_statuses = current_config&.statuses || ShopOrderFlowConfig::AVAILABLE_STATUSES

        removed_statuses = current_statuses - new_statuses
        return if removed_statuses.empty?

        # Verificar se existem pedidos em andamento nos status removidos
        blocked_statuses = removed_statuses.select do |status|
          shop.orders.where(status: status).where.not(status: [ :delivered, :cancelled ]).exists?
        end

        if blocked_statuses.any?
          status_labels = {
            "received" => "Recebido",
            "accepted" => "Aceito",
            "in_analysis" => "Em Análise",
            "in_preparation" => "Em Preparo",
            "ready" => "Pronto",
            "left_for_delivery" => "Saiu p/ Entrega",
            "delivered" => "Entregue"
          }

          names = blocked_statuses.map { |s| status_labels[s] || s }.join(", ")
          context.fail!(error: "Não é possível remover as etapas: #{names}. Existem pedidos em andamento nesses status.")
        end
      end
    end
  end
end
