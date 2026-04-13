module Fiscal
  module Clients
    class NfeIoClient
      BASE_URL  = "https://api.nfse.io/v2"
      QUERY_URL = "https://nfe.api.nfe.io/v2"

      def initialize(api_key:, company_id:)
        @api_key    = api_key
        @company_id = company_id
        @conn       = build_connection(BASE_URL)
        @query_conn = build_connection(QUERY_URL)
      end

      def issue(payload)
        response = @conn.post("companies/#{@company_id}/productinvoices", payload.to_json)
        handle_response(response)
      end

      def get_by_id(provider_id)
        response = @conn.get("companies/#{@company_id}/productinvoices/#{provider_id}")
        handle_response(response)
      end

      def get_by_access_key(access_key)
        response = @query_conn.get("productinvoices/#{access_key}")
        handle_response(response)
      end

      def pdf_url(access_key)
        "#{QUERY_URL}/productinvoices/#{access_key}.pdf"
      end

      private

      def build_connection(base_url)
        Faraday.new(url: base_url) do |conn|
          conn.headers["Content-Type"]  = "application/json"
          conn.headers["Authorization"] = "X-NFE-ApiKey #{@api_key}"
          conn.request  :json
          conn.response :json, parser_options: { symbolize_names: true }
          conn.adapter  Faraday.default_adapter
        end
      end

      def handle_response(response)
        case response.status
        when 200, 201, 202 then { success: true,  data:  response.body }
        when 400, 422       then { success: false, error: extract_error(response.body) }
        when 401            then { success: false, error: "API key inválida" }
        when 404            then { success: false, error: extract_error(response.body).presence || "Recurso não encontrado" }
        else                     { success: false, error: "Erro #{response.status}" }
        end
      end

      def extract_error(body)
        body.dig(:message) || body.dig(:errors, 0, :message) || "Erro de validação"
      end
    end
  end
end
