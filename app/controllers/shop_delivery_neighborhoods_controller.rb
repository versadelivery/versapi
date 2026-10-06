class ShopDeliveryNeighborhoodsController < ApplicationController
  before_action :set_shop_delivery_neighborhood, only: [ :update, :destroy ]

  def create
    result = ShopDeliveryNeighborhoods::Interactors::Create.call(
      params: shop_delivery_neighborhood_params,
      shop: current_shop
    )

    if result.success?
      render json: ShopDeliveryNeighborhoodSerializer.new(result.shop_delivery_neighborhood)
    else
      render json: { error: result.error }, status: :unprocessable_entity
    end
  end

  def update
    result = ShopDeliveryNeighborhoods::Interactors::Update.call(
      params: shop_delivery_neighborhood_params,
      shop_delivery_neighborhood: @shop_delivery_neighborhood
    )

    if result.success?
      render json: ShopDeliveryNeighborhoodSerializer.new(result.shop_delivery_neighborhood)
    else
      render json: { error: result.error }, status: :unprocessable_entity
    end
  end

  def destroy
    @shop_delivery_neighborhood.destroy
    render json: { message: "Shop delivery neighborhood deleted" }, status: :ok
  end

  private

  def set_shop_delivery_neighborhood
    @shop_delivery_neighborhood = ShopDeliveryNeighborhood.joins(:shop_delivery_config)
                                                          .where(shop_delivery_configs: { shop_id: current_shop.id })
                                                          .find_by(id: params[:id])
    render json: { error: "Bairro não encontrado" }, status: :not_found unless @shop_delivery_neighborhood
  end

  def shop_delivery_neighborhood_params
    params.require(:shop_delivery_neighborhood).permit(:name, :amount, :min_value_free_delivery)
  end
end
