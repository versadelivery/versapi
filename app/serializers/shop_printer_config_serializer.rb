class ShopPrinterConfigSerializer < ApplicationSerializer
  attributes :summary_enabled, :summary_automation, :summary_font_size,
             :complete_enabled, :complete_automation, :complete_font_size
end
