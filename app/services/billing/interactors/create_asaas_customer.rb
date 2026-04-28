module Billing
  module Interactors
    class CreateAsaasCustomer
      include Interactor
      include SentryCapturable

      delegate :shop, to: :context

      def call
        billing_config = shop.shop_billing_config

        unless billing_config
          context.fail!(error: "Loja não possui configuração de cobrança")
          return
        end

        if billing_config.asaas_customer_id.present?
          context.asaas_customer_id = billing_config.asaas_customer_id
          return
        end

        result = client.create_customer(customer_params(billing_config))

        if result[:success]
          billing_config.update!(asaas_customer_id: result[:data][:id])
          context.asaas_customer_id = result[:data][:id]
        else
          context.fail!(error: "Erro ao criar cliente Asaas: #{result[:error]}")
        end
      end

      private

      def client
        @client ||= AsaasClient.new
      end

      def customer_params(billing_config)
        {
          name: shop.name,
          cpfCnpj: billing_config.document.gsub(/\D/, ""),
          email: billing_config.billing_email,
          phone: shop.cellphone.gsub(/\D/, ""),
          externalReference: shop.id.to_s
        }
      end
    end
  end
end
