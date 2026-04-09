module Orders
  module Interactors
    class CreateAsaasPix
      include Interactor

      delegate :order, to: :context

      def call
        return unless order.asaas_pix?

        payment_config = order.shop.shop_payment_config

        unless payment_config&.asaas_api_key.present?
          context.fail!(error: "Loja não possui chave ASAAS configurada para PIX automático")
          return
        end

        unless payment_config.asaas_document.present?
          context.fail!(error: "CPF/CNPJ da loja não configurado para PIX automático")
          return
        end

        client = Billing::AsaasClient.new(api_key: payment_config.asaas_api_key)

        asaas_customer_id = find_or_create_shop_customer(client, payment_config)
        return if context.failure?

        payment_result = client.create_payment(payment_params(asaas_customer_id))
        unless payment_result[:success]
          context.fail!(error: "Erro ao criar cobrança PIX: #{payment_result[:error]}")
          return
        end

        payment_id = payment_result[:data][:id]
        billing_type = payment_result[:data][:billingType]
        Rails.logger.info("[AsaasPix] Payment created: id=#{payment_id} billingType=#{billing_type} status=#{payment_result[:data][:status]}")

        pix_result = fetch_pix_qr_code_with_retry(client, payment_id)
        unless pix_result[:success]
          Rails.logger.error("[AsaasPix] QR Code error for payment #{payment_id}: #{pix_result[:error]}")
          context.fail!(error: "Erro ao gerar QR Code PIX: #{pix_result[:error]}")
          return
        end

        expires_at = pix_result[:data][:expirationDate]
        order.update!(
          asaas_payment_id: payment_id,
          asaas_pix_code: pix_result[:data][:payload],
          asaas_pix_expires_at: expires_at ? Time.zone.parse(expires_at.to_s) : nil
        )
      end

      private

      def fetch_pix_qr_code_with_retry(client, payment_id, attempts: 3)
        result = nil
        attempts.times do |i|
          result = client.get_pix_qr_code(payment_id)
          return result if result[:success]
          sleep(1) if i < attempts - 1
        end
        result
      end

      def find_or_create_shop_customer(client, payment_config)
        if payment_config.asaas_pix_customer_id.present?
          result = client.find_customer(payment_config.asaas_pix_customer_id)
          return payment_config.asaas_pix_customer_id if result[:success]
        end

        result = client.create_customer(customer_params(payment_config))
        unless result[:success]
          context.fail!(error: "Erro ao criar cliente ASAAS: #{result[:error]}")
          return
        end

        customer_id = result[:data][:id]
        payment_config.update_column(:asaas_pix_customer_id, customer_id)
        customer_id
      end

      def customer_params(payment_config)
        {
          name: order.shop.name,
          cpfCnpj: payment_config.asaas_document.gsub(/\D/, ""),
          phone: order.shop.cellphone.gsub(/\D/, ""),
          externalReference: "shop_#{order.shop.id}"
        }
      end

      def payment_params(asaas_customer_id)
        {
          customer: asaas_customer_id,
          billingType: "PIX",
          value: order.total_price.to_f,
          dueDate: Time.zone.today.strftime("%Y-%m-%d"),
          description: "Pedido ##{order.id} - #{order.shop.name}",
          externalReference: "order_#{order.id}"
        }
      end
    end
  end
end
