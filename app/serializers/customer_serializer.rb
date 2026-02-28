class CustomerSerializer < ApplicationSerializer
  attributes :id, :name, :email, :cellphone, :blocked, :created_at

  attribute :orders_count do |object, params|
    if params[:shop_id]
      object.orders.where(shop_id: params[:shop_id]).count
    else
      0
    end
  end
end
