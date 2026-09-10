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

    result = DeliveryFees::Interactors::CalculateByKm.call(
      shop_delivery_config: shop.shop_delivery_config,
      destination: [ latitude.to_f, longitude.to_f ],
      items_total: quote_params[:items_total].presence&.to_d
    )

    if result.success?
      # BigDecimal seria serializado como string pelo Rails: o checkout consome
      # esses campos como número, então a conversão acontece aqui.
      render json: {
        data: {
          distance_km: result.distance_km.to_f,
          duration_minutes: result.duration_minutes,
          amount: result.amount.to_f,
          tier: {
            min_km: result.tier.min_km.to_f,
            max_km: result.tier.max_km&.to_f,
            amount: result.tier.amount.to_f
          }
        }
      }
    else
      render json: { error: result.error, distance_km: result.distance_km&.to_f }, status: :unprocessable_entity
    end
  end

  private

  def quote_params
    params.permit(:shop_id, :latitude, :longitude, :items_total)
  end
end
