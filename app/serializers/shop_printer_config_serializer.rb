class ShopPrinterConfigSerializer < ApplicationSerializer
  attributes :summary_enabled, :summary_automation, :summary_font_size, :summary_trigger,
             :complete_enabled, :complete_automation, :complete_font_size, :complete_trigger,
             :complete_show_cnpj, :complete_show_address, :complete_show_phone, :print_target,
             :summary_template, :complete_template, :desktop_version

  attribute :layout_config do |object|
    object.resolved_layout_config
  end

  attribute :desktop_connected, &:desktop_connected?
  attribute :desktop_update_required, &:desktop_update_required?
  attribute :min_desktop_connector_version do |_object|
    ShopPrinterConfig.min_desktop_connector_version
  end
  attribute :mobile_bluetooth_connected, &:mobile_bluetooth_connected?
end
