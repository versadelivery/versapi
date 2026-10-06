class ShopPrinterConfigSerializer < ApplicationSerializer
  attributes :summary_enabled, :summary_automation, :summary_font_size, :summary_trigger,
             :complete_enabled, :complete_automation, :complete_font_size, :complete_trigger
end
