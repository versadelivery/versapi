module Geo
  # Ponto recebido de fora (cliente ou PDV): número de verdade, dentro do globo e diferente de 0,0,
  # que é o valor de quem não tem localização. Fora disso devolve nil, em vez de virar 0 como em `to_f`.
  module Coordinates
    EARTH_RADIUS_KM = 6371.0

    module_function

    def parse(latitude, longitude)
      lat = Float(latitude.to_s, exception: false)
      lng = Float(longitude.to_s, exception: false)
      return nil if lat.nil? || lng.nil?
      return nil unless lat.between?(-90, 90) && lng.between?(-180, 180)
      return nil if lat.zero? && lng.zero?

      [ lat, lng ]
    end

    # Haversine: distância em linha reta, em km
    def straight_line_km(origin, destination)
      lat1, lng1, lat2, lng2 = [ *origin, *destination ].map { |degrees| degrees * Math::PI / 180 }
      a = Math.sin((lat2 - lat1) / 2)**2 + Math.cos(lat1) * Math.cos(lat2) * Math.sin((lng2 - lng1) / 2)**2

      2 * EARTH_RADIUS_KM * Math.asin(Math.sqrt([ a, 1.0 ].min))
    end
  end
end
