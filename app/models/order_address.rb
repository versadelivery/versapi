class OrderAddress < ApplicationRecord
  belongs_to :order
  belongs_to :shop_delivery_neighborhood, optional: true

  enum :delivery_fee_kind, {
    to_be_agreed: 0,
    fixed: 1,
    per_neighborhood: 2,
    per_km: 3
  }, prefix: true

  def coordinates
    return nil unless latitude.present? && longitude.present?

    [ latitude.to_f, longitude.to_f ]
  end

  def store_coordinates
    return nil unless store_latitude.present? && store_longitude.present?

    [ store_latitude.to_f, store_longitude.to_f ]
  end
end
