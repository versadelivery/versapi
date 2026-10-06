class AddPrintTriggersToShopPrinterConfigs < ActiveRecord::Migration[8.0]
  def change
    add_column :shop_printer_configs, :summary_trigger, :string, null: false, default: "received"
    add_column :shop_printer_configs, :complete_trigger, :string, null: false, default: "received"
  end
end
