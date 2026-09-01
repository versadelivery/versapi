module Geocoding
  class Client
    BASE_URL = "https://nominatim.openstreetmap.org"
    USER_AGENT = ENV.fetch("NOMINATIM_USER_AGENT", "VersaDelivery/1.0 (contato@versadelivery.com.br)")
    CACHE_TTL = 90.days
    MIN_REQUEST_INTERVAL = 1.1 # seconds — Nominatim's public usage policy caps usage at ~1 req/sec
    THROTTLE_CACHE_KEY = "geocoding:nominatim:last_request_at"
    VIEWBOX_DELTA_DEGREES = 0.5 # ~55km box around a reference point, to disambiguate street names shared by multiple cities

    def initialize
      @connection = build_connection
    end

    # near: optional { latitude:, longitude: } — biases/bounds results around a reference point
    # (e.g. the shop's own coordinates). Important for customer addresses, since the free-text
    # address input has no city/state field to disambiguate street names.
    def geocode(text, near: nil)
      return nil if text.blank?

      Rails.cache.fetch(cache_key(text, near), expires_in: CACHE_TTL) do
        fetch_coordinates(text, near)
      end
    end

    # Multiple candidate matches for a partial address (used to power an autocomplete dropdown
    # as the customer types), unlike #geocode which only keeps the top match.
    def search(text, near: nil, limit: 5)
      return [] if text.blank?

      Rails.cache.fetch(search_cache_key(text, near, limit), expires_in: CACHE_TTL) do
        fetch_suggestions(text, near, limit)
      end
    end

    # Coordinate -> human-readable address (used after the customer drags the pin, so the
    # address field reflects where they actually pinned, not just the free-text they typed).
    def reverse_geocode(latitude, longitude)
      return nil if latitude.blank? || longitude.blank?

      Rails.cache.fetch(reverse_cache_key(latitude, longitude), expires_in: CACHE_TTL) do
        fetch_address(latitude, longitude)
      end
    end

    private

    def fetch_coordinates(text, near)
      throttle!
      response = @connection.get("search", search_params(text, near))
      return nil unless response.status == 200

      results = response.body
      return nil if results.blank?

      result = results.first
      { latitude: result[:lat].to_f, longitude: result[:lon].to_f }
    rescue Faraday::Error => e
      Sentry.capture_exception(e)
      nil
    end

    def fetch_suggestions(text, near, limit)
      throttle!
      # addressdetails: 1 (unlike the plain #geocode search) so each suggestion can be formatted
      # the same short "street, number - neighborhood" way as #reverse_geocode, instead of
      # Nominatim's verbose full administrative display_name.
      response = @connection.get("search", search_params(text, near).merge(limit: limit, addressdetails: 1))
      return [] unless response.status == 200

      results = response.body
      return [] if results.blank?

      results.filter_map do |result|
        label = format_address(result[:address])
        next if label.blank?
        { label: label, latitude: result[:lat].to_f, longitude: result[:lon].to_f }
      end
    rescue Faraday::Error => e
      Sentry.capture_exception(e)
      []
    end

    def fetch_address(latitude, longitude)
      throttle!
      response = @connection.get("reverse", reverse_params(latitude, longitude))
      return nil unless response.status == 200

      result = response.body
      return nil if result.blank? || result[:address].blank?

      format_address(result[:address])
    rescue Faraday::Error => e
      Sentry.capture_exception(e)
      nil
    end

    def reverse_params(latitude, longitude)
      { lat: latitude, lon: longitude, format: "jsonv2", addressdetails: 1, "accept-language": "pt-BR" }
    end

    def format_address(address)
      street = address[:road] || address[:pedestrian] || address[:footway]
      return nil if street.blank?

      main = address[:house_number].present? ? "#{street}, #{address[:house_number]}" : street
      neighborhood = address[:suburb] || address[:neighbourhood] || address[:city_district]

      [ main, neighborhood ].compact.join(" - ")
    end

    def search_params(text, near)
      params = { q: text, format: "json", limit: 1, addressdetails: 0, countrycodes: "br" }
      if near.present?
        params[:viewbox] = viewbox_for(near)
        params[:bounded] = 1
      end
      params
    end

    def viewbox_for(near)
      min_lon = near[:longitude] - VIEWBOX_DELTA_DEGREES
      min_lat = near[:latitude] - VIEWBOX_DELTA_DEGREES
      max_lon = near[:longitude] + VIEWBOX_DELTA_DEGREES
      max_lat = near[:latitude] + VIEWBOX_DELTA_DEGREES
      "#{min_lon},#{min_lat},#{max_lon},#{max_lat}"
    end

    # Best-effort global throttle shared across Puma workers via Rails.cache. Not perfectly
    # atomic (read-then-write race), but keeps steady-state traffic near the ~1 req/sec
    # Nominatim public-instance policy.
    def throttle!
      last = Rails.cache.read(THROTTLE_CACHE_KEY)
      now = Time.current.to_f
      sleep(MIN_REQUEST_INTERVAL - (now - last)) if last && (now - last) < MIN_REQUEST_INTERVAL
      Rails.cache.write(THROTTLE_CACHE_KEY, Time.current.to_f, expires_in: 10)
    end

    def search_cache_key(text, near, limit)
      normalized = text.to_s.strip.downcase.gsub(/\s+/, " ")
      bias = near.present? ? "#{near[:latitude].round(2)},#{near[:longitude].round(2)}" : "none"
      "geocode:search:v1:#{Digest::MD5.hexdigest(normalized)}:#{bias}:#{limit}"
    end

    def cache_key(text, near)
      normalized = text.to_s.strip.downcase.gsub(/\s+/, " ")
      bias = near.present? ? "#{near[:latitude].round(2)},#{near[:longitude].round(2)}" : "none"
      "geocode:v1:#{Digest::MD5.hexdigest(normalized)}:#{bias}"
    end

    def reverse_cache_key(latitude, longitude)
      "geocode:reverse:v1:#{latitude.to_f.round(5)},#{longitude.to_f.round(5)}"
    end

    def build_connection
      Faraday.new(url: BASE_URL) do |conn|
        conn.headers["User-Agent"] = USER_AGENT
        conn.response :json, parser_options: { symbolize_names: true }
        conn.options.timeout = 5
        conn.options.open_timeout = 3
        conn.adapter Faraday.default_adapter
      end
    end
  end
end
