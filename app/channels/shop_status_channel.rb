class ShopStatusChannel < ApplicationCable::Channel
  def subscribed
    if current_actor.is_a?(User)
      stream_from "shop_status_#{current_actor.shop_id}"
    else
      reject
    end
  end

  def unsubscribed
    # Any cleanup needed when cable is disconnected
  end
end
