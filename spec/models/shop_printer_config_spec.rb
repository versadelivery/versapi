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

      order = ShopPrinterConfigs::LayoutSchema::BLOCK_ORDER
      expect(order.index("item_steps")).to be < order.index("item_prepare")
      expect(order.index("item_prepare")).to be < order.index("item_extras")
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

    it "accepts large only on item blocks of the paper vias" do
      item_blocks = ShopPrinterConfigs::LayoutSchema::ITEM_BLOCKS
      large = item_blocks.index_with { { "font_size" => "large" } }
      config = create(:shop_printer_config, shop: shop, layout_config: { "complete" => large, "summary" => large })

      %w[complete summary].each do |via|
        expect(config.reload.blocks_for(via).values_at(*item_blocks).map { |b| b["font_size"] }).to all(eq("large"))
      end

      (ShopPrinterConfigs::LayoutSchema::BLOCK_ORDER - item_blocks).each do |key|
        config.layout_config = { "summary" => { key => { "font_size" => "large" } } }
        expect(config).not_to be_valid, key
      end
      [ { "whatsapp" => { "item_name" => { "font_size" => "large" } } },
        { "complete" => { "item_name" => { "font_size" => "huge" } } } ].each do |layout|
        config.layout_config = layout
        expect(config).not_to be_valid
      end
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

    it "keeps the saved delivery observation block when an older screen saves the layout without it" do
      config = create(:shop_printer_config, shop: shop)
      expect(config.blocks_for("complete")["delivery_observation"]["enabled"]).to be(true)

      config.update!(layout_config: { "complete" => { "delivery_observation" => { "enabled" => true, "font_size" => "medium", "bold" => true } } })
      config.update!(layout_config: { "complete" => { "order_observation" => { "enabled" => false } } })

      expect(config.reload.blocks_for("complete")["delivery_observation"]).to include("enabled" => true, "font_size" => "medium", "bold" => true)
      expect(config.blocks_for("complete")["order_observation"]["enabled"]).to be(false)
      expect(config.blocks_for("summary")["delivery_observation"]["enabled"]).to be(true)
    end
  end

  describe "desktop connector version tracking" do
    let(:shop) { create(:shop) }

    it "flags desktop_update_required only when a desktop connector has been seen on an older or missing version" do
      config = create(:shop_printer_config, shop: shop, print_target: "desktop", desktop_last_seen_at: nil, desktop_version: nil)
      expect(config.desktop_update_required?).to be(false)

      config.mark_consumer_seen!("desktop", version: nil)
      expect(config.reload.desktop_update_required?).to be(true)

      config.mark_consumer_seen!("desktop", version: "1.1.54")
      expect(config.reload.desktop_version).to eq("1.1.54")
      expect(config.desktop_update_required?).to be(true)

      config.mark_consumer_seen!("desktop", version: "1.1.57")
      expect(config.reload.desktop_version).to eq("1.1.57")
      expect(config.desktop_update_required?).to be(false)

      config.mark_consumer_seen!("desktop", version: "1.2.0")
      expect(config.reload.desktop_version).to eq("1.2.0")
      expect(config.desktop_update_required?).to be(false)
    end

    it "does not flag desktop_update_required when print_target is mobile_bluetooth" do
      config = create(:shop_printer_config, shop: shop, print_target: "mobile_bluetooth", desktop_last_seen_at: Time.current, desktop_version: "1.0.0")
      expect(config.desktop_update_required?).to be(false)
    end
  end
end
