class AddWebhookSecretToShopFiscalConfigs < ActiveRecord::Migration[8.0]
  def change
    add_column :shop_fiscal_configs, :webhook_secret, :string
  end
end
