require "rails_helper"

RSpec.describe CatalogGroups::Interactors::Create do
  let(:shop) { create(:shop) }
  let(:params) do
    {
      name: "Test Group",
      description: "Test Description",
      priority: 1,
      image: Rack::Test::UploadedFile.new(Rails.root.join("spec/fixtures/files/test_image.jpg"), "image/jpeg")
    }
  end

  describe "#call" do
    subject(:service) { described_class.call(shop: shop, params: params) }

    context "when params are valid" do
      it "creates a catalog group" do
        catalog_group = service.catalog_group
        expect(catalog_group).to be_persisted
        expect(catalog_group.shop).to eq(shop)
        expect(catalog_group.name).to eq(params[:name])
        expect(catalog_group.description).to eq(params[:description])
        expect(catalog_group.priority).to eq(params[:priority])
        expect(catalog_group.image).to be_attached
      end
    end

    context "when params are invalid" do
      let(:params) do
        {
          name: "",
          priority: -1
        }
      end

      it "fails with error message" do
        expect(service.success?).to be false
        expect(service.error).to be_present
      end
    end

    context "when shop is not present" do
      subject(:service) { described_class.call(shop: nil, params: params) }

      it "fails with error message" do
        expect(service.success?).to be false
        expect(service.error).to be_present
      end
    end
  end
end
