module Fiscal
  module Builders
    class NfePayloadBuilder
      # NF-e (nfe.io) exige buyer.address completo. Pedidos sem CEP no endereço usam estes
      # valores da config da loja; se vazios, usamos fallback (Fortaleza/CE) só para completar o layout.
      DEFAULT_BUYER_CITY_IBGE = "2304400"
      DEFAULT_BUYER_CITY_NAME = "Fortaleza"
      DEFAULT_BUYER_STATE     = "CE"
      DEFAULT_BUYER_POSTAL    = "60160196"
      # CPF com dígitos verificadores válidos — usado só quando o pedido não traz documento do cliente
      # (app ainda não persiste CPF). Em produção, prefira coletar CPF/CNPJ do comprador no checkout.
      DEFAULT_CONSUMIDOR_CPF = 111_444_777_35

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
          issuer:         build_issuer,
          buyer:          build_buyer,
          items:          build_items,
          payment:        build_payment
        }
      end

      private
 
      def build_issuer
        {
          federalTaxNumber: @billing_config.document.gsub(/\D/, ""),
          stateTaxNumber: @fiscal_config.state_tax_number,
          municipalTaxNumber: @fiscal_config.municipal_tax_number,
          address: {
            state: @order.shop.address.present? ? @order.shop.address.split(",").last.strip.upcase[0, 2] : "CE"
          }
        }
      end

      def build_buyer
        {
          name: buyer_name,
          type: "NaturalPerson",
          stateTaxNumberIndicator: "NonTaxPayer",
          federalTaxNumber: buyer_federal_tax_number,
          address: build_buyer_address
        }
      end

      def buyer_federal_tax_number
        raw = @fiscal_config.buyer_consumidor_cpf.to_s.gsub(/\D/, "")
        return raw.to_i if raw.length == 11

        DEFAULT_CONSUMIDOR_CPF
      end

      def build_buyer_address
        addr = @order.order_address
        street = addr&.address.presence
        street = if street.present?
                    street
                  elsif @order.withdrawal?
                    "Retirada no estabelecimento — #{@order.shop.name}"
                  else
                    @order.shop.address.presence || "Endereço conforme pedido no aplicativo"
                  end

        district = addr&.neighborhood.presence || "Centro"
        extra = [ addr&.complement, addr&.reference ].compact.join(" ").strip.presence

        city_code = @fiscal_config.buyer_address_city_ibge_code.presence || DEFAULT_BUYER_CITY_IBGE
        city_name = @fiscal_config.buyer_address_city_name.presence || DEFAULT_BUYER_CITY_NAME
        state     = (@fiscal_config.buyer_address_state.presence || DEFAULT_BUYER_STATE).to_s.upcase[0, 2]
        postal    = normalize_postal(@fiscal_config.buyer_address_postal_code) || DEFAULT_BUYER_POSTAL

        out = {
          state: state,
          city: { code: city_code.to_s, name: city_name.to_s },
          district: district,
          street: street,
          number: "S/N",
          postalCode: postal,
          country: "BR"
        }
        out[:additionalInformation] = extra if extra.present?
        out
      end

      def normalize_postal(raw)
        return if raw.blank?

        digits = raw.to_s.gsub(/\D/, "")
        return digits if digits.length == 8

        nil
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
        if @fiscal_config.simples_nacional? || @fiscal_config.mei?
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
