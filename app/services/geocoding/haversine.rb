module Geocoding
  module Haversine
    EARTH_RADIUS_KM = 6371.0

    module_function

    def distance_km(lat1, lon1, lat2, lon2)
      return 0.0 if [ lat1, lon1, lat2, lon2 ].any?(&:nil?)

      rad_lat1 = to_rad(lat1)
      rad_lat2 = to_rad(lat2)
      delta_lat = to_rad(lat2 - lat1)
      delta_lon = to_rad(lon2 - lon1)

      a = Math.sin(delta_lat / 2)**2 +
          Math.cos(rad_lat1) * Math.cos(rad_lat2) * Math.sin(delta_lon / 2)**2
      c = 2 * Math.atan2(Math.sqrt(a), Math.sqrt(1 - a))

      EARTH_RADIUS_KM * c
    end

    def to_rad(degrees)
      degrees * Math::PI / 180
    end
  end
end
