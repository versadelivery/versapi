class CatalogItemStep < ApplicationRecord
  belongs_to :catalog_item
  has_many :catalog_item_step_options, -> { order(:position, :id) }, dependent: :destroy
  has_many :order_item_steps, dependent: :nullify

  accepts_nested_attributes_for :catalog_item_step_options, allow_destroy: true

  before_validation do
    self.print_label = print_label.to_s.strip.presence
    self.description = description.to_s.strip.presence
  end
  validates :name, presence: true
  validates :print_label, length: { maximum: 60 }, allow_nil: true
  validates :description, length: { maximum: 500 }, allow_nil: true
  validates :include_in_print, inclusion: { in: [ true, false ] }

  before_create { self.position = (catalog_item.catalog_item_steps.maximum(:position) || 0) + 1 if position.to_i.zero? }
end
