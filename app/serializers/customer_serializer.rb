class CustomerSerializer < ApplicationSerializer
  attributes :id, :name, :email, :cellphone, :blocked, :created_at

  attribute :orders_count do |object, params|
    if params[:shop_id]
      object.orders.where(shop_id: params[:shop_id]).count
    else
      0
    end
  end

  # a loja so edita quem ela mesma cadastrou (ver AdminCustomersController#require_own_customer)
  attribute :editable do |object, params|
    next nil unless params[:shop_id]

    object.created_by_shop_id == params[:shop_id]
  end

  attribute :store_credit_summary do |object, params|
    next nil unless params[:shop_id]

    scope = object.orders.where(shop_id: params[:shop_id], payment_method: :store_credit).where.not(status: :cancelled)
    open_scope = scope.where(paid_at: nil)
    paid_scope = scope.where.not(paid_at: nil)

    {
      outstanding_amount: open_scope.sum(:total_price).to_f.round(2),
      open_orders_count: open_scope.count,
      paid_amount: paid_scope.sum(:total_price).to_f.round(2),
      paid_orders_count: paid_scope.count,
      oldest_open_order_at: open_scope.minimum(:created_at),
      last_open_order_at: open_scope.maximum(:created_at)
    }
  end
end
