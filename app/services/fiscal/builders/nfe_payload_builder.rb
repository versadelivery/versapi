module Fiscal
  module Builders
    class NfePayloadBuilder
      PAYMENT_METHODS = {
        "cash"       => "Cash",
        "debit"      => "DebitCard",
        "credit"     => "CreditCard",
        "manual_pix" => "InstantPayment",
        "asaas_pix"  => "InstantPayment"
      }.freeze

      def self.call(order:, fiscal_config:, billing_config:)
        new(order, fiscal_config, billing_config).build
      end

      def initialize(order, fiscal_config, billing_config)
        @order          = order
        @fiscal_config  = fiscal_config
        @billing_config = billing_config
      end

      def build
        {
          operationType:  "Outgoing",
          purposeType:    "Normal",
          destination:    "Internal_Operation",
          consumerType:   "FinalConsumer",
          presenceType:   "Internet",
          buyer:          build_buyer,
          items:          build_items,
          payment:        build_payment
        }
      end

      private

      def build_buyer
        { name: buyer_name, type: "NaturalPerson", stateTaxNumberIndicator: "NonTaxPayer" }
      end

      def build_items
        @order.order_items.map.with_index(1) { |item, idx| build_item(item, idx) }
      end

      def build_item(item, idx)
        { code: idx.to_s, description: item.name, ncm: @fiscal_config.ncm_default,
          cfop: 5102, unit: "UN", quantity: item.quantity,
          unitAmount: item.price.to_f, totalAmount: item.total_price.to_f,
          totalIndicator: true, tax: build_tax }
      end

      def build_tax
        if @fiscal_config.simples_nacional?
          { icms: { origin: "0", csosn: "102" }, pis: { cst: "07" }, cofins: { cst: "07" } }
        else
          { icms: { origin: "0", cst: "00", baseTax: 0.0, rate: 0.0, amount: 0.0 },
            pis: { cst: "01", amount: 0.0, rate: 0.65, baseTax: 0.0 },
            cofins: { cst: "01", amount: 0.0, rate: 3.0, baseTax: 0.0 } }
        end
      end

      def build_payment
        method = PAYMENT_METHODS.fetch(@order.payment_method.to_s, "Other")
        [ { paymentDetail: [ { method: method, paymentType: "InCash",
                               amount: @order.total_price.to_f } ] } ]
      end

      def buyer_name
        @order.customer&.name.presence || @order.customer_name.presence || "Consumidor Final"
      end
    end
  end
end
