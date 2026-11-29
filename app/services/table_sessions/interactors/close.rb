module TableSessions
  module Interactors
    class Close
      include Interactor
      include SentryCapturable

      PAYMENT_METHODS = %w[cash debit credit manual_pix food_voucher].freeze

      delegate :shop, :table_session, :params, :user, to: :context

      # Fechar a comanda é o acerto da mesa: os pedidos viram "entregue" e pagos na forma escolhida, e a
      # taxa de serviço é rateada entre eles (manual_adjustment). Assim tudo entra no extrato e no caixa.
      def call
        validate_ownership

        table_session.with_lock do
          validate_status
          orders = table_session.orders.where.not(status: :cancelled).order(:id).to_a

          if orders.any?
            method = params[:payment_method].to_s
            context.fail!(error: "Informe a forma de pagamento da comanda") if method.blank?
            context.fail!(error: "Forma de pagamento inválida") unless PAYMENT_METHODS.include?(method)

            subtotal = orders.sum { |order| order.total_price.to_d }
            fee_amount = calculate_service_fee(subtotal)
            settle_orders(orders, subtotal, fee_amount, method)
            total = subtotal + fee_amount
          else
            subtotal = params[:total_amount].to_d
            fee_amount = calculate_service_fee(subtotal)
            total = subtotal + fee_amount
          end

          table_session.update!(
            status: :closed,
            closed_by: user,
            closed_at: Time.current,
            total_amount: total,
            service_fee_amount: fee_amount,
            notes: params[:notes] || table_session.notes
          )
        end
      rescue StandardError => e
        capture_and_fail!(e)
      end

      private

      def settle_orders(orders, subtotal, fee_amount, method)
        remaining = fee_amount
        orders.each_with_index do |order, index|
          share = if index == orders.size - 1 then remaining
          elsif subtotal.positive? then (fee_amount * order.total_price.to_d / subtotal).round(2)
          else 0
          end
          remaining -= share
          order.skip_status_flow = true # fechar a comanda acerta a mesa: vai direto para "entregue"
          order.update!(
            manual_adjustment: order.manual_adjustment.to_d + share,
            total_price: order.total_price.to_d + share,
            payment_method: method,
            status: :delivered,
            paid_at: order.paid_at || Time.current
          )
        end
      end

      def calculate_service_fee(subtotal)
        config = shop.shop_payment_config
        return 0.to_d unless config&.service_fee_enabled?

        (subtotal.to_d * config.service_fee_percentage.to_d / 100).round(2)
      end

      def validate_ownership
        return if table_session.shop_id == shop.id
        context.fail!(error: "Não autorizado")
      end

      def validate_status
        return if table_session.open?
        context.fail!(error: "Comanda já está fechada")
      end
    end
  end
end
