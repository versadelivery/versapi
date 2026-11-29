module Orders
  module Interactors
    # Pedido mínimo para ENTREGA feito pelo cliente. O site já bloqueia, mas a regra tem que valer também na API
    # (quem chama direto não passa pelo site). Mesma conta do site: itens - cupom + acréscimo/desconto da forma.
    # Pedidos lançados pela equipe (PDV) e de mesa não passam por aqui.
    class ValidateMinimumOrder
      include Interactor

      delegate :order, :shop, :params, :created_by_user_id, to: :context

      def call
        return if created_by_user_id.present? || order.table_session_id.present? || order.withdrawal?

        minimum = shop.shop_delivery_config&.minimum_order_value.to_d
        return unless minimum.positive?

        value = order.total_items_price.to_d - order.discount_amount.to_d + order.payment_adjustment_amount.to_d
        return if value >= minimum

        order.coupon&.decrement!(:usage_count)
        order.destroy
        context.fail!(error: "Valor mínimo para entrega: R$ #{format('%.2f', minimum).tr('.', ',')}")
      end
    end
  end
end
