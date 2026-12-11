class AddPrinterConnectionPresenceToShopPrinterConfigs < ActiveRecord::Migration[8.0]
  def change
    add_column :shop_printer_configs, :desktop_last_seen_at, :datetime
    add_column :shop_printer_configs, :mobile_bluetooth_last_seen_at, :datetime
  end
end
