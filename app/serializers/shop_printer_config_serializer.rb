class ShopPrinterConfigSerializer < ApplicationSerializer
  attributes :summary_enabled, :summary_automation, :summary_font_size, :summary_trigger,
             :complete_enabled, :complete_automation, :complete_font_size, :complete_trigger,
             :complete_show_cnpj, :complete_show_address, :complete_show_phone, :print_target,
             :summary_template, :complete_template

  attribute :layout_config do |object|
    object.resolved_layout_config
  end

  attribute :desktop_connected, &:desktop_connected?
  attribute :mobile_bluetooth_connected, &:mobile_bluetooth_connected?
end
