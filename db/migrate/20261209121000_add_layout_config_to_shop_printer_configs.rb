class AddLayoutConfigToShopPrinterConfigs < ActiveRecord::Migration[8.0]
  def up
    add_column :shop_printer_configs, :layout_config, :jsonb, default: {}, null: false

    execute <<~SQL.squish
      UPDATE shop_printer_configs
      SET summary_font_size = 'medium'
      WHERE summary_font_size = 'large'
    SQL

    execute <<~SQL.squish
      UPDATE shop_printer_configs
      SET complete_font_size = 'medium'
      WHERE complete_font_size = 'large'
    SQL

    ShopPrinterConfig.reset_column_information
    ShopPrinterConfig.find_each do |config|
      overrides = {}
      overrides["shop_cnpj"] = { "enabled" => false } if config.complete_show_cnpj == false
      if config.complete_show_address == false
        overrides["shop_address"] = { "enabled" => false }
        overrides["customer_address"] = { "enabled" => false }
      end
      overrides["customer_phone"] = { "enabled" => false } if config.complete_show_phone == false
      next if overrides.empty?

      config.update_columns(layout_config: { "complete" => overrides })
    end
  end

  def down
    remove_column :shop_printer_configs, :layout_config
  end
end
