module Geo
  # Resultado normalizado de roteamento viário, independente do provider.
  # `geometry` é a lista de pontos [latitude, longitude] do traçado, usada só
  # para desenhar o trajeto — o cálculo da taxa depende apenas da distância.
  Route = Struct.new(:distance_km, :duration_minutes, :geometry, keyword_init: true) do
    def to_h
      { distance_km: distance_km, duration_minutes: duration_minutes, geometry: geometry }
    end
  end
end
