class OrderItemExtra < ApplicationRecord
  belongs_to :order_item
  belongs_to :catalog_item_extra, optional: true

  validates :name, presence: true
  validates :price, presence: true, numericality: { greater_than_or_equal_to: 0 }
end
