class ShopPaymentConfig < ApplicationRecord
  belongs_to :shop

  validates :shop_id, uniqueness: true
end
