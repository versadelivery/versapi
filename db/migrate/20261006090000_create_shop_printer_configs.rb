class CreateShopPrinterConfigs < ActiveRecord::Migration[8.0]
  def change
    create_table :shop_printer_configs do |t|
      t.references :shop, null: false, foreign_key: true, index: { unique: true }
      t.boolean :summary_enabled, null: false, default: true
      t.string :summary_automation, null: false, default: "manual"
      t.string :summary_font_size, null: false, default: "medium"
      t.boolean :complete_enabled, null: false, default: true
      t.string :complete_automation, null: false, default: "manual"
      t.string :complete_font_size, null: false, default: "medium"

      t.timestamps
    end
  end
end
