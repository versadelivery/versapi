module Orders
  module Interactors
    # Pagamento dividido: grava as 2 partes (valor final de cada forma, já com o acréscimo/desconto dela).
    class CreateOrderPayments
      include Interactor
      include SentryCapturable

      delegate :order, :payments, to: :context

      def call
        return if payments.blank?

        payments.each do |part|
          order.order_payments.create!(payment_method: part[:payment_method], amount: part[:amount], adjustment_amount: part[:adjustment_amount] || 0)
        end
      end
    end
  end
end
