class CatalogItemStepOption < ApplicationRecord
  belongs_to :catalog_item_step
  has_many :order_item_steps, dependent: :nullify

  has_one_attached :image
  include ValidatesImage

  scope :active, -> { where(active: true) }

  validates :name, presence: true
  validates :price, numericality: { greater_than_or_equal_to: 0 }

  # Em filho já salvo o Rails descarta os erros se nenhuma coluna mudou: sem isto, trocar só a foto pulava a validação.
  def changed? = super || errors.include?(:image)

  before_create { self.position = (catalog_item_step.catalog_item_step_options.maximum(:position) || 0) + 1 if position.to_i.zero? }
end
