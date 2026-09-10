# Traçado do trajeto de um pedido, usado apenas para desenhar o mapa no painel.
# Parte sempre das coordenadas gravadas no pedido — inclusive as da loja — para
# que o trajeto exibido continue batendo com a distância cobrada, mesmo que a
# loja mude de endereço depois.
class Orders::DeliveryRoutesController < ApplicationController
  def show
    order = Order.find_by(id: params[:order_id], shop_id: current_shop.id)
    return render json: { error: "Pedido não encontrado" }, status: :not_found if order.nil?

    address = order.order_address
    origin = address&.store_coordinates
    destination = address&.coordinates

    if origin.blank? || destination.blank?
      return render json: { error: "Pedido sem localização registrada" }, status: :unprocessable_entity
    end

    route = Geo::Provider.current.route(origin: origin, destination: destination)

    render json: {
      data: {
        origin: { latitude: origin.first, longitude: origin.last },
        destination: { latitude: destination.first, longitude: destination.last },
        distance_km: route.distance_km.to_f,
        duration_minutes: route.duration_minutes,
        geometry: route.geometry
      }
    }
  rescue Geo::Providers::Error => e
    render json: { error: e.message }, status: :service_unavailable
  end
end
