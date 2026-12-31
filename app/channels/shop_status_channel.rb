class ShopStatusChannel < ApplicationCable::Channel
  def subscribed
    shop = resolve_target_shop
    if current_actor.is_a?(User) && shop.present?
      stream_from "shop_status_#{shop.id}"
    else
      reject
    end
  end

  def unsubscribed
    # Any cleanup needed when cable is disconnected
  end

  private

  def resolve_target_shop
    return nil unless current_actor.is_a?(User)

    if params[:shop_id].present?
      shop = Shop.find_by(id: params[:shop_id])
      shop if shop && current_actor.can_access_shop?(shop)
    else
      current_actor.default_accessible_shop
    end
  end
end
