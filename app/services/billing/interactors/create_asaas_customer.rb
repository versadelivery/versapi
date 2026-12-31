module Billing
  module Interactors
    class CreateAsaasCustomer
      include Interactor
      include SentryCapturable

      delegate :group, :shop, to: :context

      def call
        target_group = group || shop&.group
        billing_config = target_group&.shop_billing_config

        unless billing_config
          context.fail!(error: "Loja não possui configuração de cobrança")
          return
        end

        if billing_config.asaas_customer_id.present?
          context.asaas_customer_id = billing_config.asaas_customer_id
          return
        end

        result = client.create_customer(customer_params(target_group, billing_config))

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

      def customer_params(target_group, billing_config)
        primary = shop || target_group.primary_shop
        {
          name: target_group.name,
          cpfCnpj: billing_config.document.gsub(/\D/, ""),
          email: billing_config.billing_email,
          phone: primary&.cellphone.to_s.gsub(/\D/, ""),
          externalReference: "group_#{target_group.id}"
        }
      end
    end
  end
end
