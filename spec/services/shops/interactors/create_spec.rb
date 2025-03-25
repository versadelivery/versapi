require "rails_helper"

RSpec.describe Shops::Interactors::Create do
  let(:shop_params) do
    {
      name: "My Shop",
      cellphone: "(11) 99999-9999"
    }
  end

  describe "#call" do
    subject(:service) { described_class.call(shop_params: shop_params) }

    context "when params are valid" do
      it "creates a shop" do
        expect { service }.to change(Shop, :count).by(1)

        shop = service.shop
        expect(shop).to be_persisted
        expect(shop.name).to eq(shop_params[:name])
        expect(shop.cellphone).to eq(shop_params[:cellphone])
      end
    end

    context "when params are invalid" do
      let(:shop_params) { { name: "", cellphone: "" } }

      it "fails with error message" do
        expect { service }.not_to change(Shop, :count)
        expect(service.success?).to be false
        expect(service.error).to be_present
      end
    end
  end
end
