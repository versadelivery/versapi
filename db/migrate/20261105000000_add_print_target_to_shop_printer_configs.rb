class AddPrintTargetToShopPrinterConfigs < ActiveRecord::Migration[8.0]
  def change
    add_column :shop_printer_configs, :print_target, :string, default: "desktop", null: false
    add_check_constraint :shop_printer_configs, "print_target IN ('desktop', 'mobile_bluetooth')", name: "shop_printer_configs_print_target_check"
  end
end
