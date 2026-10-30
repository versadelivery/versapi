require "rails_helper"

RSpec.describe Orders::Organizers::Create do
  let(:shop) { create(:shop, approved: true) }
  let(:customer) { create(:customer) }
  let(:group) { create(:catalog_group, shop: shop) }
  let(:item) { create(:catalog_item, catalog_group: group, price: 20.0, price_with_discount: nil) }
  let!(:config) { create(:shop_delivery_config, :fixed, shop: shop, amount: 5.0) }

  before { allow_any_instance_of(Shop).to receive(:is_closed?).and_return(false) }

  def place(withdrawal:, created_by_user_id: nil)
    described_class.call(
      customer: customer,
      created_by_user_id: created_by_user_id,
      params: ActionController::Parameters.new(
        shop_id: shop.id,
        withdrawal: withdrawal,
        payment_method: "cash",
        address: { address: "Rua A", number: "10", neighborhood: "Centro" },
        items: [ { catalog_item_id: item.id, quantity: 1 } ]
      ).permit!
    )
  end

  context "with delivery and pickup on" do
    it "creates a delivery order" do
      expect { place(withdrawal: false) }.to change(Order, :count).by(1)
    end

    it "creates a pickup order" do
      expect { place(withdrawal: true) }.to change(Order, :count).by(1)
    end
  end

  context "with delivery off" do
    before { config.update!(accepts_delivery: false) }

    it "refuses a customer delivery order and creates nothing" do
      result = nil

      expect { result = place(withdrawal: false) }.not_to change(Order, :count)
      expect(result).to be_failure
      expect(result.error).to eq("Esta loja não está aceitando entrega no momento.")
    end

    it "still creates a customer pickup order" do
      expect { place(withdrawal: true) }.to change(Order, :count).by(1)
    end

    it "lets the staff launch a delivery order" do
      expect { place(withdrawal: false, created_by_user_id: create(:user, shop: shop).id) }.to change(Order, :count).by(1)
    end
  end

  context "with pickup off" do
    before { config.update!(accepts_pickup: false) }

    it "refuses a customer pickup order and creates nothing" do
      result = nil

      expect { result = place(withdrawal: true) }.not_to change(Order, :count)
      expect(result.error).to eq("Esta loja não está aceitando retirada no momento.")
    end

    it "still creates a customer delivery order" do
      expect { place(withdrawal: false) }.to change(Order, :count).by(1)
    end

    it "lets the staff launch a pickup order, like a table order" do
      expect { place(withdrawal: true, created_by_user_id: create(:user, shop: shop).id) }.to change(Order, :count).by(1)
    end
  end
end
