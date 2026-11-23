require "rails_helper"

RSpec.describe OrderAddressSerializer do
  let(:shop) { create(:shop) }
  let(:order) { create(:order, shop: shop) }

  def attributes_for(record)
    described_class.new(record).serializable_hash[:data][:attributes]
  end

  it "usa o texto do bairro quando existe" do
    address = create(:order_address, order: order, neighborhood: "Centro")

    expect(attributes_for(address)).to include(neighborhood: "Centro")
  end

  it "usa o nome do bairro cadastrado quando a taxa é por bairro e o texto está vazio" do
    config = shop.shop_delivery_config || create(:shop_delivery_config, :per_neighborhood, shop: shop)
    area = ShopDeliveryNeighborhood.create!(shop_delivery_config: config, name: "Aldeota", amount: 5)
    address = create(:order_address, order: order, neighborhood: nil, shop_delivery_neighborhood: area)

    expect(attributes_for(address)).to include(neighborhood: "Aldeota")
  end
end
