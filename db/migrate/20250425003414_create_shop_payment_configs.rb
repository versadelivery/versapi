class CreateShopPaymentConfigs < ActiveRecord::Migration[8.0]
  def change
    create_table :shop_payment_configs do |t|
      t.references :shop, null: false, foreign_key: true
      t.boolean :cash, default: true
      t.boolean :debit, default: true
      t.boolean :credit, default: true
      t.boolean :manual_pix, default: false

      t.timestamps
    end
  end
end
