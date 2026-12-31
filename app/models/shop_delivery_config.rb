class ShopDeliveryConfig < ApplicationRecord
  belongs_to :shop

  attr_accessor :skip_location_validation

  has_many :shop_delivery_neighborhoods, dependent: :destroy
  has_many :shop_delivery_distance_tiers, dependent: :destroy

  enum :delivery_fee_kind, {
    to_be_agreed: 0,
    fixed: 1,
    per_neighborhood: 2,
    per_km: 3
  }
  enum :pickup_adjustment_type, { none: 0, discount: 1, surcharge: 2 }, prefix: :pickup_adjustment
  enum :pickup_value_type, { fixed: 0, percentage: 1 }, prefix: :pickup_value

  validates :delivery_fee_kind, presence: true
  validates :amount, presence: true, if: -> { fixed? || per_neighborhood? }
  validates :amount, numericality: { greater_than_or_equal_to: 0 }, if: -> { fixed? || per_neighborhood? }
  validates :min_value_free_delivery, numericality: { greater_than_or_equal_to: 0 }, allow_nil: true
  validates :minimum_order_value, numericality: { greater_than_or_equal_to: 0 }, allow_nil: true
  validates :delivery_time_min, :delivery_time_max, numericality: { only_integer: true, greater_than: 0 }, allow_nil: true
  validate :delivery_time_range_ordered
  validates :latitude, :longitude, presence: true, if: -> { per_km? && !skip_location_validation }
  validates :latitude, numericality: { greater_than_or_equal_to: -90, less_than_or_equal_to: 90 }, allow_nil: true
  validates :longitude, numericality: { greater_than_or_equal_to: -180, less_than_or_equal_to: 180 }, allow_nil: true
  validates :max_delivery_distance_km, numericality: { greater_than: 0 }, allow_nil: true
  validates :pickup_adjustment_value, numericality: { greater_than_or_equal_to: 0 }
  validate :at_least_one_order_type_accepted

  def delivery_fee_by_neighborhood?
    delivery_fee_kind == "per_neighborhood"
  end

  def delivery_fee_by_km?
    delivery_fee_kind == "per_km"
  end

  def coordinates
    return nil unless latitude.present? && longitude.present?

    [ latitude.to_f, longitude.to_f ]
  end

  def distance_tier_for(distance_km)
    shop_delivery_distance_tiers.ordered.find { |tier| tier.covers?(distance_km) }
  end

  # Mínimo do frete grátis na faixa: o dela, se tiver; senão o da "Taxa Gratuita" geral. nil = sem frete grátis por valor.
  # Prévia, pedido e edição do pedido usam esta mesma regra.
  def free_delivery_minimum_for(tier)
    [ tier.min_value_free_delivery, min_value_free_delivery ].find { |value| value&.positive? }
  end

  def within_delivery_range?(distance_km)
    return true if max_delivery_distance_km.blank?

    distance_km <= max_delivery_distance_km
  end

  # O cronômetro de atraso do painel usa shops.estimated_delivery_time: acompanha o tempo máximo exibido na loja
  after_save :sync_estimated_delivery_time, if: -> { saved_change_to_delivery_time_max? && delivery_time_max.present? }

  private

  def sync_estimated_delivery_time
    shop.update_column(:estimated_delivery_time, delivery_time_max)
  end

  def delivery_time_range_ordered
    return if delivery_time_min.blank? || delivery_time_max.blank? || delivery_time_min <= delivery_time_max

    errors.add(:delivery_time_max, "deve ser maior ou igual ao tempo mínimo")
  end

  def at_least_one_order_type_accepted
    return if accepts_delivery? || accepts_pickup?

    errors.add(:base, "Deixe pelo menos uma opção ligada: entrega ou retirada")
  end
end
