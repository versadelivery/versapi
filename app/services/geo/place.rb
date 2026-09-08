module Geo
  # Resultado normalizado de geocoding, independente do provider.
  Place = Struct.new(:label, :street, :neighborhood, :city, :state, :latitude, :longitude, keyword_init: true) do
    def to_h
      {
        label: label,
        street: street,
        neighborhood: neighborhood,
        city: city,
        state: state,
        latitude: latitude,
        longitude: longitude
      }
    end
  end
end
