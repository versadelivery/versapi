module Geocoding
  class ViaCepClient
    BASE_URL = "https://viacep.com.br"
    CACHE_TTL = 30.days

    def initialize
      @connection = build_connection
    end

    def lookup(cep)
      digits = cep.to_s.gsub(/\D/, "")
      return nil unless digits.length == 8

      Rails.cache.fetch(cache_key(digits), expires_in: CACHE_TTL) do
        fetch_address(digits)
      end
    end

    private

    def fetch_address(digits)
      response = @connection.get("ws/#{digits}/json/")
      return nil unless response.status == 200

      body = response.body
      return nil if body.blank? || body[:erro]

      {
        address: body[:logradouro],
        neighborhood: body[:bairro],
        city: body[:localidade],
        state: body[:uf]
      }
    rescue Faraday::Error => e
      Sentry.capture_exception(e)
      nil
    end

    def cache_key(digits)
      "via_cep:v1:#{digits}"
    end

    def build_connection
      Faraday.new(url: BASE_URL) do |conn|
        conn.response :json, parser_options: { symbolize_names: true }
        conn.options.timeout = 5
        conn.options.open_timeout = 3
        conn.adapter Faraday.default_adapter
      end
    end
  end
end
