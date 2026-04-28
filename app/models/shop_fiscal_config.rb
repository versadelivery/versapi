class ShopFiscalConfig < ApplicationRecord
  belongs_to :shop

  enum :provider,    { nfe_io: 0 }
  enum :tax_regime,  { simples_nacional: 0, lucro_presumido: 1, lucro_real: 2, mei: 3 }
  enum :environment, { sandbox: 0, production: 1 }

  validates :shop_id, uniqueness: true
end
