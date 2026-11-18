module Orders
  module Interactors
    # Libera um pedido agendado: refaz os preços (vale o preço do dia da entrega), tira de "Agendados" e põe no
    # fluxo normal. Chamado pelo job no horário e pelo botão do lojista (liberar antes). É idempotente: com o lock
    # na linha do pedido, quem chegar depois encontra o pedido já liberado e não faz nada (sem duplicidade).
    class ReleaseScheduled
      include Interactor
      include SentryCapturable

      delegate :order, to: :context

      def call
        order.with_lock do
          unless order.scheduled_pending?
            context.already_released = true
            next
          end

          recalculate_prices
          now = Time.current
          order.update!(status: first_status, scheduled_released_at: now,
                        scheduled_confirmed_at: order.scheduled_confirmed_at || now)
        end

        # A impressão "ao receber" não rodou na criação (pedido agendado não imprime): roda agora
        OrderPrintJobs::EnqueueAutomatic.call(order, trigger: "received") unless context.already_released
      rescue Interactor::Failure
        raise
      rescue StandardError => e
        capture_and_fail!(e)
      end

      private

      # No horário o pedido entra em "Recebido" (como qualquer pedido novo); lojas com aceite automático seguem para a etapa seguinte
      def first_status
        return "received" unless order.shop.auto_accept_orders?

        order.shop.shop_order_flow_config&.statuses&.second || "accepted"
      end

      def recalculate_prices
        shop = order.shop
        order.order_items.includes(:catalog_item, order_item_extras: :catalog_item_extra,
                                                  order_item_steps: :catalog_item_step_option).find_each do |item|
          refresh_item(item)
        end

        order.update!(total_items_price: order.order_items.sum(:total_price))
        recalculate_delivery_fee(shop)
        recalculate_coupon
        order.update!(payment_adjustment_amount: 0)
        Orders::Interactors::ApplyPaymentMethodAdjustment.call(order: order, params: { payment_method: order.payment_method })
        Orders::Interactors::ApplyPickupAdjustment.call(order: order, shop: shop)
        Orders::Interactors::CalculateOrderTotal.call(order: order)
      end

      def refresh_item(item)
        catalog_item = item.catalog_item
        return unless catalog_item

        item.update!(price: catalog_item.price, price_with_discount: catalog_item.price_with_discount)
        item.order_item_extras.each { |extra| extra.update!(price: extra.catalog_item_extra.price) if extra.catalog_item_extra }
        item.order_item_steps.each { |step| step.update!(price: step.catalog_item_step_option.price) if step.catalog_item_step_option }
        OrderItems::Interactors::CalculateTotal.call(order_item: item.reload)
      end

      # Frete por km mantém o valor fechado na criação (a rota não é refeita); os outros dependem do total dos itens
      def recalculate_delivery_fee(shop)
        return if order.withdrawal?
        return unless %w[fixed per_neighborhood].include?(shop.shop_delivery_config&.delivery_fee_kind)

        Orders::Interactors::CalculateDeliveryFee.call(order: order, shop: shop, address: order.order_address)
      end

      # O cupom já foi contado na criação: aqui só se refaz o valor do desconto sobre o novo total dos itens
      def recalculate_coupon
        coupon = order.coupon
        return unless coupon

        items_total = order.total_items_price
        below_minimum = coupon.minimum_order_value.present? && coupon.minimum_order_value > 0 && items_total < coupon.minimum_order_value
        discount = if below_minimum
          0
        elsif coupon.fixed_value?
          [ coupon.value, items_total ].min
        else
          (items_total * (coupon.value / 100.0)).round(2)
        end
        order.update!(discount_amount: discount)
      end
    end
  end
end
