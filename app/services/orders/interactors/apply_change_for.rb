module Orders
  module Interactors
    class ApplyChangeFor
      include Interactor
      include SentryCapturable

      ERROR_TOO_LOW = "O valor para troco deve ser maior ou igual ao valor a pagar em dinheiro".freeze
      ERROR_INVALID = "Valor para troco inválido".freeze

      delegate :order, :params, to: :context

      def call
        raw = params[:change_for]
        return if raw.blank?
        return unless order.cash_payment?

        value = parse_amount(raw)
        context.fail!(error: ERROR_INVALID) if value.nil? || !value.positive?
        context.fail!(error: ERROR_TOO_LOW) if value.round(2) < order.cash_payment_amount.round(2)

        order.update!(change_for: value.round(2))
      end

      private

      def parse_amount(raw)
        BigDecimal(raw.to_s.strip.tr(",", "."))
      rescue ArgumentError
        nil
      end
    end
  end
end
