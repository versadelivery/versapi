class AddBuyerConsumidorCpfToShopFiscalConfigs < ActiveRecord::Migration[8.0]
  def change
    add_column :shop_fiscal_configs, :buyer_consumidor_cpf, :string
  end
end
