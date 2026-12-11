require "rails_helper"

RSpec.describe ShopPrinterConfig, type: :model do
  subject { build(:shop_printer_config) }

  it { should belong_to(:shop) }
  it { should validate_uniqueness_of(:shop_id) }
  it { should validate_inclusion_of(:summary_automation).in_array(%w[manual automatic]) }
  it { should validate_inclusion_of(:complete_automation).in_array(%w[manual automatic]) }
  it { should validate_inclusion_of(:summary_font_size).in_array(%w[small medium]) }
  it { should validate_inclusion_of(:complete_font_size).in_array(%w[small medium]) }

  describe "layout_config" do
    let(:shop) { create(:shop) }

    it "resolves independent defaults for complete and summary vias" do
      config = create(:shop_printer_config, shop: shop)
      resolved = config.resolved_layout_config

      expect(resolved.dig("complete", "shop_name")).to include("enabled" => true, "bold" => true, "centered" => true, "font_size" => "medium")
      expect(resolved.dig("complete", "order_total")).to include("enabled" => true, "bold" => true, "font_size" => "medium")
      expect(resolved.dig("summary", "shop_name", "enabled")).to be(false)
      expect(resolved.dig("summary", "customer_phone", "enabled")).to be(false)
      expect(resolved.dig("summary", "item_unit_price", "enabled")).to be(false)
      expect(resolved.dig("summary", "item_total_price", "enabled")).to be(false)
      expect(resolved.dig("summary", "item_prepare")).to include("enabled" => true, "bold" => true, "inverted" => true)
      expect(resolved.dig("summary", "order_observation")).to include("enabled" => true, "bold" => true)
      expect(resolved.dig("whatsapp", "shop_name")).to include("enabled" => true, "bold" => true)
      expect(resolved.dig("whatsapp", "payment", "enabled")).to be(true)
    end

    it "forces centered to false on item line blocks" do
      config = create(:shop_printer_config, shop: shop, layout_config: {
        "complete" => {
          "item_quantity_unit" => { "enabled" => true, "centered" => true, "font_size" => "medium" },
          "item_name" => { "enabled" => true, "centered" => true, "font_size" => "medium" },
          "item_unit_price" => { "enabled" => true, "centered" => true, "font_size" => "medium" },
          "item_total_price" => { "enabled" => true, "centered" => true, "font_size" => "medium" }
        }
      })

      ShopPrinterConfigs::LayoutSchema::NO_CENTER_BLOCKS.each do |block_key|
        expect(config.resolved_layout_config.dig("complete", block_key, "centered")).to be(false)
      end
    end

    it "rejects large font size inside layout_config" do
      config = build(:shop_printer_config, shop: shop, layout_config: {
        "complete" => { "shop_name" => { "font_size" => "large" } }
      })

      expect(config).not_to be_valid
      expect(config.errors[:layout_config].join).to include("small ou medium")
    end

    it "syncs legacy visibility flags with complete layout blocks" do
      config = create(:shop_printer_config, shop: shop)
      config.update!(layout_config: {
        "complete" => {
          "shop_cnpj" => { "enabled" => false },
          "customer_address" => { "enabled" => false },
          "customer_phone" => { "enabled" => false }
        }
      })

      expect(config.complete_show_cnpj).to be(false)
      expect(config.complete_show_address).to be(false)
      expect(config.complete_show_phone).to be(false)
    end
  end
end
