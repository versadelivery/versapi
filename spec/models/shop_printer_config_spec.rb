require "rails_helper"

RSpec.describe ShopPrinterConfig, type: :model do
  subject { build(:shop_printer_config) }

  it { should belong_to(:shop) }
  it { should validate_uniqueness_of(:shop_id) }
  it { should validate_inclusion_of(:summary_automation).in_array(%w[manual automatic]) }
  it { should validate_inclusion_of(:complete_automation).in_array(%w[manual automatic]) }
  it { should validate_inclusion_of(:summary_font_size).in_array(%w[medium large]) }
  it { should validate_inclusion_of(:complete_font_size).in_array(%w[medium large]) }
end
