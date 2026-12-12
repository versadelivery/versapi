class AddDesktopVersionToShopPrinterConfigs < ActiveRecord::Migration[8.0]
  def change
    add_column :shop_printer_configs, :desktop_version, :string
  end
end
