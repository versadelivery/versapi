FactoryBot.define do
  factory :shop_printer_config do
    shop
    summary_enabled { true }
    summary_automation { "manual" }
    summary_font_size { "medium" }
    summary_trigger { "received" }
    complete_enabled { true }
    complete_automation { "manual" }
    complete_font_size { "medium" }
    complete_trigger { "received" }
  end
end
