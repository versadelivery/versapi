class ShopResellerConfig < ApplicationRecord
  belongs_to :shop

  PIX_KEY_TYPES = %w[cpf cnpj email phone random].freeze

  validates :pix_key_type, inclusion: { in: PIX_KEY_TYPES }, allow_blank: true
end
