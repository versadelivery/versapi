module Billing
  class AsaasClient
    BASE_URL = ENV.fetch("ASAAS_API_URL", "https://sandbox.asaas.com/api/v3")

    def initialize(api_key: nil)
      @api_key = api_key || ENV.fetch("ASAAS_API_KEY")
      @connection = build_connection
    end

    def create_customer(params)
      response = @connection.post("customers", params.to_json)
      handle_response(response)
    end

    def find_customer(customer_id)
      response = @connection.get("customers/#{customer_id}")
      handle_response(response)
    end

    def create_payment(params)
      response = @connection.post("payments", params.to_json)
      handle_response(response)
    end

    def get_payment(payment_id)
      response = @connection.get("payments/#{payment_id}")
      handle_response(response)
    end

    def cancel_payment(payment_id)
      response = @connection.delete("payments/#{payment_id}")
      handle_response(response)
    end

    def get_pix_qr_code(payment_id)
      response = @connection.get("payments/#{payment_id}/pixQrCode")
      Rails.logger.info("[AsaasClient] pixQrCode status=#{response.status} body=#{response.body.inspect}")
      handle_response(response)
    end

    private

    def build_connection
      Faraday.new(url: BASE_URL) do |conn|
        conn.headers["Content-Type"] = "application/json"
        conn.headers["access_token"] = @api_key
        conn.request :json
        conn.response :json, parser_options: { symbolize_names: true }
        conn.adapter Faraday.default_adapter
      end
    end

    def handle_response(response)
      case response.status
      when 200, 201
        { success: true, data: response.body }
      when 400, 422
        { success: false, error: extract_error(response.body) }
      when 401
        { success: false, error: "Não autorizado - verifique a API key" }
      when 404
        { success: false, error: "Recurso não encontrado" }
      else
        { success: false, error: "Erro inesperado: #{response.status}" }
      end
    end

    def extract_error(body)
      if body.is_a?(Hash)
        body.dig(:errors, 0, :description) || body[:message] || "Erro de validação"
      else
        "Erro de validação"
      end
    end
  end
end
