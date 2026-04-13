class AddBuyerAddressDefaultsToShopFiscalConfigs < ActiveRecord::Migration[8.0]
  def change
    add_column :shop_fiscal_configs, :buyer_address_city_ibge_code, :string
    add_column :shop_fiscal_configs, :buyer_address_city_name, :string
    add_column :shop_fiscal_configs, :buyer_address_state, :string
    add_column :shop_fiscal_configs, :buyer_address_postal_code, :string
  end
end
