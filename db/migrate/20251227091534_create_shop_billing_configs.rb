class CreateShopBillingConfigs < ActiveRecord::Migration[8.0]
  def change
    create_table :shop_billing_configs do |t|
      t.references :shop, null: false, foreign_key: true, index: { unique: true }
      t.string :asaas_customer_id
      t.string :document
      t.string :billing_email
      t.boolean :billing_active, default: true

      t.timestamps
    end
  end
end
