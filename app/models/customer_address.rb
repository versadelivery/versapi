class CustomerAddress < ApplicationRecord
  belongs_to :customer
  belongs_to :group, class_name: "ShopGroup", inverse_of: :customer_addresses
  belongs_to :shop, optional: true
  belongs_to :shop_delivery_neighborhood, optional: true

  validates :address, presence: true
  validate :neighborhood_belongs_to_group

  before_validation :ensure_group
  before_validation :strip_fields
  before_save :unset_other_defaults, if: :is_default?

  scope :for_group, ->(group_or_id) { where(group_id: group_or_id.is_a?(ShopGroup) ? group_or_id.id : group_or_id) }
  scope :for_shop, ->(shop) { where(group_id: shop.group_id) }
  scope :ordered, -> { order(is_default: :desc, updated_at: :desc) }

  # mesmo endereço = mesma rua, número e bairro no grupo (sem diferenciar maiúsculas)
  def self.find_same(customer:, address:, number:, neighborhood:, group: nil, shop: nil)
    target_group_id = group&.id || shop&.group_id || customer.group_id
    where(customer_id: customer.id, group_id: target_group_id)
      .where("LOWER(address) = ? AND LOWER(COALESCE(number, '')) = ? AND LOWER(COALESCE(neighborhood, '')) = ?",
             address.to_s.strip.downcase, number.to_s.strip.downcase, neighborhood.to_s.strip.downcase)
      .first
  end

  # Quando o cliente usa endereço salvo em outra filial do mesmo grupo, casa o bairro pelo nome na loja atual
  def matching_neighborhood_for(target_shop)
    return nil unless target_shop&.shop_delivery_config

    if shop_delivery_neighborhood&.shop_delivery_config_id == target_shop.shop_delivery_config.id
      return shop_delivery_neighborhood
    end

    target_name = (neighborhood.presence || shop_delivery_neighborhood&.name).to_s.strip.downcase
    return nil if target_name.blank?

    target_shop.shop_delivery_config.shop_delivery_neighborhoods
               .find_by("LOWER(name) = ?", target_name)
  end

  private

  def ensure_group
    self.group ||= shop&.group || customer&.group
  end

  def neighborhood_belongs_to_group
    return if shop_delivery_neighborhood.blank?

    neighborhood_shop = shop_delivery_neighborhood.shop_delivery_config&.shop
    return if neighborhood_shop && neighborhood_shop.group_id == group_id

    errors.add(:shop_delivery_neighborhood, "não pertence a esta loja")
  end

  def strip_fields
    %i[address number neighborhood complement reference].each do |field|
      self[field] = self[field].to_s.strip.presence
    end
  end

  def unset_other_defaults
    CustomerAddress.where(customer_id: customer_id, group_id: group_id, is_default: true).where.not(id: id)
                   .update_all(is_default: false)
  end
end
