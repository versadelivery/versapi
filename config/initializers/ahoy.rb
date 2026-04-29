class Ahoy::Store < Ahoy::DatabaseStore
end

Ahoy.api = true
Ahoy.server_side_visits = :when_needed
Ahoy.geocode = false
