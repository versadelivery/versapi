module Orders
  module Interactors
    # Confere se a(s) forma(s) de pagamento podem ser usadas neste canal: o cliente só vê o que está ligado
    # para o site; a equipe (PDV) só vê o que está ligado para o PDV. Também valida o pagamento dividido.
    class ValidatePayment
      include Interactor
      include SentryCapturable

      # Fiado e PIX automático ficam de fora da divisão (dependem de baixa e de cobrança do valor inteiro)
      SPLIT_METHODS = %w[cash debit credit manual_pix food_voucher].freeze
      PDV_FLAGS = %w[cash debit credit manual_pix store_credit food_voucher].freeze

      delegate :shop, :params, :created_by_user_id, to: :context

      def call
        return if params[:table_session_id].present?
        return if config.blank?

        raw = Array(params[:payments]).map { |entry| entry.respond_to?(:to_unsafe_h) ? entry.to_unsafe_h : entry.to_h }
        raw.present? ? validate_split!(raw) : validate_single!(params[:payment_method].to_s)
      end

      private

      def config
        @config ||= shop&.shop_payment_config
      end

      def staff?
        created_by_user_id.present?
      end

      def validate_single!(method)
        return if method.blank?

        context.fail!(error: "Forma de pagamento indisponível") unless allowed?(method)
      end

      def validate_split!(raw)
        context.fail!(error: "Esta loja não aceita pagamento dividido") unless config.allow_split_payment
        context.fail!(error: "Informe exatamente 2 formas de pagamento") unless raw.size == 2

        payments = raw.map do |entry|
          entry = entry.with_indifferent_access
          { payment_method: entry[:payment_method].to_s, amount: parse_amount(entry[:amount]) }
        end
        methods = payments.map { |p| p[:payment_method] }
        context.fail!(error: "As duas formas de pagamento devem ser diferentes") unless methods.uniq.size == 2
        context.fail!(error: "Esta forma de pagamento não pode ser dividida") unless methods.all? { |m| SPLIT_METHODS.include?(m) }
        context.fail!(error: "Forma de pagamento indisponível") unless methods.all? { |m| allowed?(m) }
        context.fail!(error: "Valores do pagamento inválidos") unless payments.all? { |p| p[:amount] > 0 }

        context.payments = payments
      end

      def allowed?(method)
        return false unless Order.payment_methods.key?(method)
        return config.public_send(method) == true unless staff?
        return config.asaas_pix == true if method == "asaas_pix"

        PDV_FLAGS.include?(method) && config.public_send("#{method}_pdv") == true
      end

      def parse_amount(value)
        BigDecimal(value.to_s.tr(",", "."))
      rescue ArgumentError
        BigDecimal("0")
      end
    end
  end
end
