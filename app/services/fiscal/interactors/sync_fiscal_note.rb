module Fiscal
  module Interactors
    class SyncFiscalNote
      include Interactor

      delegate :fiscal_note, to: :context

      STATUS_MAP = {
        "Issued"                 => :issued,
        "Error"                  => :error,
        "Cancelled"              => :cancelled,
        "Processing"             => :processing,
        "WaitingCalculateTaxes"  => :processing
      }.freeze

      def call
        result = client.get_by_id(fiscal_note.provider_id)
        result[:success] ? apply_sync(result[:data]) : context.fail!(error: result[:error])
      end

      private

      def apply_sync(data)
        access_key = data.dig(:nfe, :accessKey)
        fiscal_note.update!(
          status:     STATUS_MAP.fetch(data[:status].to_s, :pending),
          nfe_number: data.dig(:nfe, :number),
          nfe_series: data.dig(:nfe, :serie),
          access_key: access_key,
          pdf_url:    (client.pdf_url(access_key) if access_key.present?),
          issued_at:  data[:issuedOn]
        )
      end

      def client
        config = fiscal_note.shop.shop_fiscal_config
        @client ||= Fiscal::Clients::NfeIoClient.new(
          api_key: config.api_token, company_id: config.company_id
        )
      end
    end
  end
end
