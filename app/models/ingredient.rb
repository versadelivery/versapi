class Ingredient < ApplicationRecord
  belongs_to :shop
  has_many :catalog_items_ingredients, dependent: :destroy
  has_many :catalog_items, through: :catalog_items_ingredients

  validates :name, presence: true, uniqueness: { scope: :shop_id, case_sensitive: false }

  scope :in_stock_only, -> { where(in_stock: true) }
  scope :out_of_stock, -> { where(in_stock: false) }
end
