class CatalogItemStepOption < ApplicationRecord
  belongs_to :catalog_item_step
  has_many :order_item_steps, dependent: :nullify

  validates :name, presence: true
  validates :price, numericality: { greater_than_or_equal_to: 0 }
end
