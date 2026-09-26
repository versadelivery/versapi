class CatalogItemPrepareMethod < ApplicationRecord
  belongs_to :catalog_item
  has_many :order_item_prepare_methods, dependent: :nullify

  validates :name, presence: true
end
