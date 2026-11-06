class CustomerAddress < ApplicationRecord
  belongs_to :customer
  belongs_to :shop
  belongs_to :shop_delivery_neighborhood, optional: true

  validates :address, presence: true
  validate :neighborhood_belongs_to_shop

  before_validation :strip_fields
  before_save :unset_other_defaults, if: :is_default?

  scope :for_shop, ->(shop) { where(shop_id: shop.id) }
  scope :ordered, -> { order(is_default: :desc, updated_at: :desc) }

  # mesmo endereço = mesma rua, número e bairro (sem diferenciar maiúsculas)
  def self.find_same(customer:, shop:, address:, number:, neighborhood:)
    where(customer_id: customer.id, shop_id: shop.id)
      .where("LOWER(address) = ? AND LOWER(COALESCE(number, '')) = ? AND LOWER(COALESCE(neighborhood, '')) = ?",
             address.to_s.strip.downcase, number.to_s.strip.downcase, neighborhood.to_s.strip.downcase)
      .first
  end

  private

  def neighborhood_belongs_to_shop
    return if shop_delivery_neighborhood.blank?
    return if shop_delivery_neighborhood.shop_delivery_config&.shop_id == shop_id

    errors.add(:shop_delivery_neighborhood, "não pertence a esta loja")
  end

  def strip_fields
    %i[address number neighborhood complement reference].each do |field|
      self[field] = self[field].to_s.strip.presence
    end
  end

  def unset_other_defaults
    CustomerAddress.where(customer_id: customer_id, shop_id: shop_id, is_default: true).where.not(id: id)
                   .update_all(is_default: false)
  end
end
