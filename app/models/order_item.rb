class OrderItem < ApplicationRecord
  belongs_to :order
  belongs_to :catalog_item, optional: true

  audited associated_with: :order

  has_many :order_item_extras, dependent: :destroy
  has_many :order_item_prepare_methods, dependent: :destroy
  has_many :order_item_complements, dependent: :destroy
  has_many :order_item_steps, dependent: :destroy

  enum :item_type, {
    unit: 0,
    weight_per_kg: 1,
    weight_per_g: 2
  }

  validates :quantity, numericality: { greater_than: 0 }, allow_nil: true
  validates :weight, numericality: { greater_than: 0 }, allow_nil: true
end
