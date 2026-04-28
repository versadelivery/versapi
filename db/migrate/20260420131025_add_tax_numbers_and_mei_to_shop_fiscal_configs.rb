class AddTaxNumbersAndMeiToShopFiscalConfigs < ActiveRecord::Migration[8.0]
  def change
    add_column :shop_fiscal_configs, :state_tax_number, :string
    add_column :shop_fiscal_configs, :municipal_tax_number, :string
  end
end
