class AddAsaasDocumentToShopPaymentConfigs < ActiveRecord::Migration[8.0]
  def change
    add_column :shop_payment_configs, :asaas_document, :string
    add_column :shop_payment_configs, :asaas_pix_customer_id, :string
  end
end
