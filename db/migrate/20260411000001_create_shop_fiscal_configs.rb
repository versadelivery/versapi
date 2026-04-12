class CreateShopFiscalConfigs < ActiveRecord::Migration[8.0]
  def change
    create_table :shop_fiscal_configs do |t|
      t.references :shop, null: false, foreign_key: true, index: { unique: true }
      t.integer    :provider,    null: false, default: 0
      t.string     :api_token
      t.string     :company_id
      t.string     :ncm_default, default: "21069090"
      t.integer    :tax_regime,  null: false, default: 0
      t.integer    :environment, null: false, default: 0
      t.boolean    :enabled,     null: false, default: false

      t.timestamps
    end
  end
end
