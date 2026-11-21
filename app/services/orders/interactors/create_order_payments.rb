module Orders
  module Interactors
    # Pagamento dividido: grava as 2 partes e confere que a soma fecha com o total do pedido.
    class CreateOrderPayments
      include Interactor
      include SentryCapturable

      TOLERANCE = BigDecimal("0.01")

      delegate :order, :payments, to: :context

      def call
        return if payments.blank?

        order.reload
        if (payments.sum { |p| p[:amount] } - order.total_price).abs > TOLERANCE
          order.destroy
          context.fail!(error: "A soma dos pagamentos precisa ser igual ao total do pedido")
        end

        payments.each { |p| order.order_payments.create!(payment_method: p[:payment_method], amount: p[:amount]) }
      end
    end
  end
end
