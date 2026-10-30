class AddCompleteReceiptVisibilityToShopPrinterConfigs < ActiveRecord::Migration[8.0]
  def change
    add_column :shop_printer_configs, :complete_show_cnpj, :boolean, null: false, default: true
    add_column :shop_printer_configs, :complete_show_address, :boolean, null: false, default: true
    add_column :shop_printer_configs, :complete_show_phone, :boolean, null: false, default: true
  end
end
