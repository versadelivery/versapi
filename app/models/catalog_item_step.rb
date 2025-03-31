class CatalogItemStep < ApplicationRecord
  belongs_to :catalog_item
  has_many :catalog_item_step_options, dependent: :destroy

  validates :name, presence: true
end
