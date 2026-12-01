class ShopDeliveryNeighborhood < ApplicationRecord
  belongs_to :shop_delivery_config

  has_many :catalog_items_free_delivery_neighborhoods, dependent: :destroy

  validates :name, presence: true
  validates :name, uniqueness: { scope: :shop_delivery_config }

  validates :amount, presence: true, numericality: { greater_than_or_equal_to: 0 }
  validates :min_value_free_delivery, numericality: { greater_than_or_equal_to: 0 }, allow_nil: true
end
