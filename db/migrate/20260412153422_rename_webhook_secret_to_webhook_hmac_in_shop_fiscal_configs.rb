class RenameWebhookSecretToWebhookHmacInShopFiscalConfigs < ActiveRecord::Migration[8.0]
  def change
    rename_column :shop_fiscal_configs, :webhook_secret, :webhook_hmac
  end
end
