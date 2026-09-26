class CatalogItemStep < ApplicationRecord
  belongs_to :catalog_item
  has_many :catalog_item_step_options, dependent: :destroy
  has_many :order_item_steps, dependent: :nullify

  accepts_nested_attributes_for :catalog_item_step_options, allow_destroy: true

  validates :name, presence: true
end
