module Orders
  module Interactors
    # Troca entrega <-> retirada no painel. A taxa de entrega e o ajuste de retirada saem do tipo do pedido, então o valor
    # é refeito junto (ChangePayment roda em seguida). Pedido que já saiu para entrega/foi entregue não muda de tipo.
    class ChangeOrderType
      include Interactor
      include SentryCapturable

      delegate :order, :params, to: :context

      def call
        return unless params.key?(:withdrawal)

        withdrawal = ActiveModel::Type::Boolean.new.cast(params.delete(:withdrawal))
        return if withdrawal.nil? || withdrawal == order.withdrawal?

        context.fail!(message: "Pedido pronto, que saiu para entrega ou foi entregue não pode mudar entre entrega e retirada") if Order::ITEMS_LOCKED_STATUSES.include?(order.status)
        context.fail!(message: "Pedido cancelado não pode mudar entre entrega e retirada") if order.cancelled?

        withdrawal ? to_pickup : to_delivery
        context.order_type_changed = true
      rescue ActiveRecord::RecordInvalid => e
        context.fail!(message: e.message)
      end

      private

      def to_pickup
        order.update!(withdrawal: true, delivery_fee: 0, delivery_person_user_id: nil, delivery_person: nil)
        Orders::Interactors::ApplyPickupAdjustment.call!(order: order, shop: order.shop)
      end

      def to_delivery
        address = order.order_address
        context.fail!(message: "Informe o endereço de entrega antes de mudar para entrega") if address.blank? || address.address.blank?
        kind = order.shop.shop_delivery_config&.delivery_fee_kind
        context.fail!(message: "Esta loja calcula a taxa pela distância: crie um novo pedido de entrega com o endereço confirmado") if kind == "per_km"
        context.fail!(message: "Escolha o bairro de entrega do endereço antes de mudar para entrega") if kind == "per_neighborhood" && address.shop_delivery_neighborhood.blank?

        order.update!(withdrawal: false, pickup_adjustment_amount: 0)
        Orders::Interactors::CalculateDeliveryFee.call!(order: order, address: address, shop: order.shop)
      end
    end
  end
end
