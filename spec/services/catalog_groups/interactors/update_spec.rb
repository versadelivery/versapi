require "rails_helper"

RSpec.describe CatalogGroups::Interactors::Update do
  describe "#call" do
    let(:shop) { create(:shop) }
    let(:group) { create(:catalog_group, shop: shop) }
    let(:params) { { name: "New Name" } }

    context "when group belongs to shop" do
      subject(:service) { described_class.call(shop: shop, group: group, params: params) }

      it "updates the group" do
        expect(service.success?).to be true
        expect(group.reload.name).to eq("New Name")
      end
    end

    context "when group does not belong to shop" do
      let(:other_shop) { create(:shop) }
      let(:group) { create(:catalog_group, shop: other_shop) }
      subject(:service) { described_class.call(shop: shop, group: group, params: params) }

      it "fails with error message" do
        expect(service.success?).to be false
      end
    end

    context "when name is empty" do
      let(:params) { { name: "" } }
      subject(:service) { described_class.call(shop: shop, group: group, params: params) }

      it "fails with error message" do
        expect(service.success?).to be false
      end
    end
  end
end
