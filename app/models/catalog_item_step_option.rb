class CatalogItemStepOption < ApplicationRecord
  belongs_to :catalog_item_step
  has_many :order_item_steps, dependent: :nullify

  scope :active, -> { where(active: true) }

  validates :name, presence: true
  validates :price, numericality: { greater_than_or_equal_to: 0 }

  before_create { self.position = (catalog_item_step.catalog_item_step_options.maximum(:position) || 0) + 1 if position.to_i.zero? }
end
