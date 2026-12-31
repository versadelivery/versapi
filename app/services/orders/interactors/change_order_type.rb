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
        config = order.shop.shop_delivery_config
        context.fail!(message: "Configure a entrega da loja antes de mudar para entrega") if config.blank?
        context.fail!(message: "Esta loja calcula a taxa pela distância: crie um novo pedido de entrega com o endereço confirmado") if config.delivery_fee_by_km?

        address = delivery_address(config)
        context.fail!(message: "Informe o endereço de entrega antes de mudar para entrega") if address.address.blank?
        address.save!

        order.update!(withdrawal: false, pickup_adjustment_amount: 0)
        Orders::Interactors::CalculateDeliveryFee.call!(order: order, address: address, shop: order.shop)
      end

      # O endereço enviado na própria troca vale aqui. Sai de params para o Update não gravar o bairro em texto por cima.
      def delivery_address(config)
        data = params.delete(:address)
        data = {} unless data.is_a?(Hash)

        address = order.order_address || order.build_order_address
        address.assign_attributes(data.slice(:address, :number, :neighborhood, :complement, :reference).compact_blank)
        address.delivery_fee_kind = config.delivery_fee_kind
        assign_neighborhood(address, config, data[:shop_delivery_neighborhood_id]) if config.delivery_fee_by_neighborhood?
        address
      end

      def assign_neighborhood(address, config, id)
        if id.present?
          neighborhood = ShopDeliveryNeighborhood.find_by(id: id, shop_delivery_config_id: config.id)
          context.fail!(message: "Bairro não atendido pela loja") if neighborhood.blank?
          address.shop_delivery_neighborhood = neighborhood
        elsif address.shop_delivery_neighborhood&.shop_delivery_config_id != config.id
          context.fail!(message: "Escolha o bairro de entrega do endereço antes de mudar para entrega")
        end

        address.neighborhood = nil
      end
    end
  end
end
