class OrderItem < ApplicationRecord
  MAX_QUANTITY = 9999

  belongs_to :order, inverse_of: :order_items
  belongs_to :catalog_item, optional: true

  audited associated_with: :order

  has_many :order_item_extras, -> { order(:id) }, dependent: :destroy
  has_many :order_item_prepare_methods, -> { order(:id) }, dependent: :destroy
  has_many :order_item_complements, -> { order(:id) }, dependent: :destroy
  has_many :order_item_steps, -> { order(:id) }, dependent: :destroy

  enum :item_type, {
    unit: 0,
    weight_per_kg: 1,
    weight_per_g: 2
  }

  validates :quantity, numericality: { greater_than: 0 }, allow_nil: true
  validates :weight, numericality: { greater_than: 0 }, allow_nil: true
  validates :price, numericality: { greater_than_or_equal_to: 0 }, allow_nil: true

  # Pedido pronto, que saiu para entrega ou foi entregue: itens congelados em qualquer caminho (HTTP, WebSocket, console)
  LOCKED_FIELDS = %w[price quantity weight weight_total total_price price_with_discount item_type catalog_item_id].freeze
  validate :items_not_locked, on: :update
  before_destroy :ensure_not_locked, unless: :destroyed_by_association

  def locked_by_order?
    Order::ITEMS_LOCKED_STATUSES.include?(Order.where(id: order_id).pick(:status))
  end

  def weighed?
    weight_per_kg? || weight_per_g?
  end

  # Peso de todas as unidades da linha (weight_total: já vem somado da etiqueta; senão é por unidade)
  def total_weight
    return unless weight

    weight_total? ? weight : weight * (quantity || 1)
  end

  private

  def items_not_locked
    return unless (changed & LOCKED_FIELDS).any? && locked_by_order?

    errors.add(:base, Orders::Interactors::EnsureItemsEditable::MESSAGE)
  end

  def ensure_not_locked
    return unless locked_by_order?

    errors.add(:base, Orders::Interactors::EnsureItemsEditable::MESSAGE)
    throw :abort
  end
end
