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

    it "is invalid with an unknown scale_label_mode, without raising" do
      shop.scale_label_mode = "price"

      expect(shop).not_to be_valid
      expect(shop.errors[:scale_label_mode]).to be_present
    end

    it "is invalid with an unknown barcode_not_found_action, without raising" do
      shop.barcode_not_found_action = "ignore"

      expect(shop).not_to be_valid
      expect(shop.errors[:barcode_not_found_action]).to be_present
    end
  end
end
