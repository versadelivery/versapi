class OrderAddress < ApplicationRecord
  belongs_to :order
  belongs_to :shop_delivery_neighborhood, optional: true
end
