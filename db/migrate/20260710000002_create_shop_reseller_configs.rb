class CreateShopResellerConfigs < ActiveRecord::Migration[8.0]
  def change
    create_table :shop_reseller_configs do |t|
      t.references :shop, null: false, foreign_key: true, index: { unique: true }
      t.string :pix_key
      t.string :pix_key_type
      t.string :document
      t.string :bank_name
      t.string :bank_agency
      t.string :bank_account

      t.timestamps
    end
  end
end
