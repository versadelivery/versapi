require "rails_helper"

RSpec.describe "Order manual PIX key serialization", type: :request do
  let(:shop) { create(:shop, approved: true) }
  let!(:payment_config) do
    config = shop.shop_payment_config || shop.build_shop_payment_config
    config.update!(
      manual_pix: true,
      manual_pix_payment_moment: "on_order",
      pix_key: "contato@acouguepeixaria.com.br"
    )
    config
  end

  it "includes manual_pix_key on GET /orders/:id for manual_pix on_order" do
    order = create(
      :order,
      shop: shop,
      payment_method: "manual_pix",
      manual_pix_payment_moment: "on_order"
    )

    get "/orders/#{order.id}", params: { order_token: order.reload.public_token }

    expect(response).to have_http_status(:ok)
    attrs = JSON.parse(response.body).dig("data", "attributes")
    expect(attrs["manual_pix_payment_moment"]).to eq("on_order")
    expect(attrs["manual_pix_key"]).to eq("contato@acouguepeixaria.com.br")
  end

  it "returns nil manual_pix_key when manual_pix_payment_moment is on_delivery" do
    payment_config.update!(manual_pix_payment_moment: "on_delivery")
    order = create(
      :order,
      shop: shop,
      payment_method: "manual_pix",
      manual_pix_payment_moment: "on_delivery"
    )

    get "/orders/#{order.id}", params: { order_token: order.reload.public_token }

    expect(response).to have_http_status(:ok)
    attrs = JSON.parse(response.body).dig("data", "attributes")
    expect(attrs["manual_pix_key"]).to be_nil
  end

  it "returns nil manual_pix_key for non-PIX payment methods" do
    order = create(:order, shop: shop, payment_method: "cash")

    get "/orders/#{order.id}", params: { order_token: order.reload.public_token }

    expect(response).to have_http_status(:ok)
    attrs = JSON.parse(response.body).dig("data", "attributes")
    expect(attrs["manual_pix_key"]).to be_nil
  end

  it "includes manual_pix_key for split payments containing manual_pix" do
    order = create(:order, shop: shop, payment_method: "cash", total_price: 50.0)
    order.order_payments.create!(payment_method: "cash", amount: 20.0)
    order.order_payments.create!(payment_method: "manual_pix", amount: 30.0)

    get "/orders/#{order.id}", params: { order_token: order.reload.public_token }

    expect(response).to have_http_status(:ok)
    attrs = JSON.parse(response.body).dig("data", "attributes")
    expect(attrs["manual_pix_key"]).to eq("contato@acouguepeixaria.com.br")
  end

  it "persists manual_pix_payment_moment as on_order when creating an order via Orders::Interactors::Create" do
    result = Orders::Interactors::Create.call(
      shop: shop,
      customer: create(:customer),
      params: { withdrawal: true, payment_method: "manual_pix" }
    )

    expect(result).to be_success
    expect(result.order.reload.manual_pix_payment_moment).to eq("on_order")

    get "/orders/#{result.order.id}", params: { order_token: result.order.reload.public_token }
    attrs = JSON.parse(response.body).dig("data", "attributes")
    expect(attrs["manual_pix_payment_moment"]).to eq("on_order")
    expect(attrs["manual_pix_key"]).to eq("contato@acouguepeixaria.com.br")
  end
end
