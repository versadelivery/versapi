# Prévia da taxa de entrega por quilometragem exibida no checkout. O valor
# retornado aqui é apenas informativo — a taxa gravada no pedido é sempre
# recalculada em Orders::Interactors::CalculateDeliveryFee.
class DeliveryQuotesController < ActionController::API
  def create
    shop = Shop.find_by(id: quote_params[:shop_id]) || Shop.find_by(slug: quote_params[:shop_id])
    return render json: { error: "Loja não encontrada" }, status: :not_found if shop.nil?

    latitude = quote_params[:latitude]
    longitude = quote_params[:longitude]
    return render json: { error: "Coordenadas obrigatórias" }, status: :bad_request if latitude.blank? || longitude.blank?

    destination = Geo::Coordinates.parse(latitude, longitude)
    if destination.nil?
      return render json: { error: "Localização da entrega inválida. Marque o ponto no mapa de novo" }, status: :unprocessable_entity
    end

    result = DeliveryFees::Interactors::CalculateByKm.call(
      shop_delivery_config: shop.shop_delivery_config,
      destination: destination,
      items_total: quote_params[:items_total].presence&.to_d,
      catalog_items: load_shop_catalog_items(shop)
    )

    if result.success?
      # BigDecimal seria serializado como string pelo Rails: o checkout consome
      # esses campos como número, então a conversão acontece aqui.
      render json: {
        data: {
          distance_km: result.distance_km.to_f,
          duration_minutes: result.duration_minutes,
          estimated: result.estimated,
          amount: result.amount.to_f,
          free_delivery_reason: result.free_delivery_reason,
          free_delivery_item_name: result.free_delivery_item_name,
          free_delivery_minimum: result.free_delivery_minimum&.to_f,
          tier: {
            min_km: result.tier.min_km.to_f,
            max_km: result.tier.max_km&.to_f,
            amount: result.tier.amount.to_f,
            min_value_free_delivery: result.tier.min_value_free_delivery&.to_f
          }
        }
      }
    else
      render json: { error: result.error, distance_km: result.distance_km&.to_f }, status: :unprocessable_entity
    end
  end

  private

  def load_shop_catalog_items(shop)
    item_ids = Array(quote_params[:catalog_item_ids]).reject(&:blank?).map(&:to_i).uniq
    return [] if item_ids.empty?

    CatalogItem.joins(:catalog_group)
               .where(catalog_groups: { shop_id: shop.id }, id: item_ids)
               .includes(:free_delivery_neighborhoods)
               .to_a
  end

  def quote_params
    params.permit(:shop_id, :latitude, :longitude, :items_total, catalog_item_ids: [])
  end
end
