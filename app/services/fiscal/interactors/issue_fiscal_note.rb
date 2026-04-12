module Fiscal
  module Interactors
    class IssueFiscalNote
      include Interactor

      delegate :order, to: :context

      def call
        validate_config!
        note   = find_or_create_note
        result = client.issue(build_payload)
        result[:success] ? persist_success(note, result[:data]) : persist_error(note, result[:error])
      rescue Interactor::Failure
        raise
      rescue StandardError => e
        context.fail!(error: e.message)
      end

      private

      def validate_config!
        context.fail!(error: "Configuração fiscal ausente") unless fiscal_config&.enabled?
        context.fail!(error: "CNPJ não configurado")       unless billing_config&.document.present?
      end

      def find_or_create_note
        FiscalNote.find_or_create_by!(shop: order.shop, order: order) do |n|
          n.status   = :pending
          n.provider = "nfe_io"
        end
      end

      def build_payload
        Fiscal::Builders::NfePayloadBuilder.call(
          order: order, fiscal_config: fiscal_config, billing_config: billing_config
        )
      end

      def client
        @client ||= Fiscal::Clients::NfeIoClient.new(
          api_key: fiscal_config.api_token, company_id: fiscal_config.company_id
        )
      end

      def persist_success(note, data)
        note.update!(status: :processing, provider_id: data[:id])
        context.fiscal_note = note
      end

      def persist_error(note, error)
        note.update!(status: :error, error_message: error)
        context.fail!(error: error)
      end

      def fiscal_config  = order.shop.shop_fiscal_config
      def billing_config = order.shop.shop_billing_config
    end
  end
end
