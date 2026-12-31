module Shops
  # Geocodifica silenciosamente o endereço de uma loja/filial para preencher latitude/longitude
  # quando o lojista não marcou o pin no mapa (ex.: entrega fixa, por bairro ou filial recém-criada).
  # Nunca bloqueia nem falha o fluxo principal caso o provedor esteja indisponível.
  module Geocoder
    module_function

    def fill_coordinates(shop, force: false)
      return nil if shop.nil?
      return nil if Rails.env.test? && !force
      return [ shop.latitude.to_f, shop.longitude.to_f ] if !force && shop.latitude.present? && shop.longitude.present?

      queries = candidate_queries(shop)
      return nil if queries.empty?

      provider = Geo::Provider.current
      place = nil
      queries.each do |query|
        place = Array(provider.autocomplete(text: query)).find { |p| p.latitude.present? && p.longitude.present? }
        break if place
      end
      return nil unless place

      shop.update_columns(latitude: place.latitude.to_f, longitude: place.longitude.to_f)
      [ place.latitude.to_f, place.longitude.to_f ]
    rescue StandardError => e
      Rails.logger.warn("[Shops::Geocoder] Falha ao geocodificar loja ##{shop.id}: #{e.class} #{e.message}")
      nil
    end

    def candidate_queries(shop)
      list = []

      structured = [
        [ shop.address_street, shop.address_number ].map { |p| p.to_s.strip }.compact_blank.join(", "),
        shop.address_neighborhood.to_s.strip,
        [ shop.address_city, shop.address_state ].map { |p| p.to_s.strip }.compact_blank.join(", ")
      ].compact_blank.join(", ")
      list << structured if structured.present?

      raw_address = shop.address.to_s.strip
      list << raw_address if raw_address.present? && !list.include?(raw_address)

      city_fallback = [ shop.address_city, shop.address_state ].map { |p| p.to_s.strip }.compact_blank.join(", ")
      list << city_fallback if city_fallback.present? && !list.include?(city_fallback)

      list.uniq
    end
  end
end
