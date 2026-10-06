module Geo
  # Resultado normalizado de geocoding, independente do provider.
  Place = Struct.new(:label, :street, :road, :house_number, :neighborhood, :city, :state, :latitude, :longitude, keyword_init: true) do
    def to_h
      {
        label: label,
        street: street,
        road: road,
        house_number: house_number,
        neighborhood: neighborhood,
        city: city,
        state: state,
        latitude: latitude,
        longitude: longitude
      }
    end
  end
end
