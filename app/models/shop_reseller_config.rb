class ShopResellerConfig < ApplicationRecord
  belongs_to :group, class_name: "ShopGroup", inverse_of: :shop_reseller_config
  belongs_to :shop, optional: true

  PIX_KEY_TYPES = %w[cpf cnpj email phone random].freeze

  before_validation :sync_group_and_shop

  validates :group_id, uniqueness: true
  validates :pix_key_type, inclusion: { in: PIX_KEY_TYPES }, allow_blank: true

  private

  def sync_group_and_shop
    self.group ||= shop&.group
    self.shop ||= group&.primary_shop
  end
end
