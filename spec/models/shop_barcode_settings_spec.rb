require "rails_helper"

RSpec.describe Shop, type: :model do
  describe "barcode reader settings" do
    let(:shop) { create(:shop) }

    it "defaults barcode_not_found_action to notice and scale_label_mode to weight" do
      expect(shop).to have_attributes(barcode_not_found_action: "notice", scale_label_mode: "weight")
    end

    it "accepts every documented value" do
      shop.update!(barcode_not_found_action: :quick_create, scale_label_mode: :total)

      expect(shop.reload).to have_attributes(barcode_not_found_action: "quick_create", scale_label_mode: "total")
    end

    it "raises on an unknown scale_label_mode" do
      expect { shop.scale_label_mode = "price" }.to raise_error(ArgumentError, /scale_label_mode/)
    end

    it "raises on an unknown barcode_not_found_action" do
      expect { shop.barcode_not_found_action = "ignore" }.to raise_error(ArgumentError, /barcode_not_found_action/)
    end
  end
end
