require "rails_helper"

RSpec.describe "Multiloja Delivery Person Isolation", type: :request do
  let!(:group) { create(:shop_group, name: "Rede Express", slug: "rede-express") }
  let!(:shop_a) { create(:shop, group: group, name: "Loja A", slug: "loja-a", approved: true, status: :published, address: "Rua A, 100", cellphone: "85999990001") }
  let!(:shop_b) { create(:shop, group: group, name: "Loja B", slug: "loja-b", approved: true, status: :published, address: "Rua B, 200", cellphone: "85999990002") }

  let!(:master) { create(:user, group: group, shop: shop_a, role: :owner) }
  let!(:deliverer_a) { create(:user, group: group, shop: shop_a, role: :delivery_man, name: "Carlos Moto") }
  let!(:deliverer_b) { create(:user, group: group, shop: shop_b, role: :delivery_man, name: "Diego Moto") }

  let!(:order_a) { create(:order, shop: shop_a, status: :ready, withdrawal: false) }
  let!(:order_b) { create(:order, shop: shop_b, status: :ready, withdrawal: false) }

  def headers_for(user, shop_id: nil)
    token = Auth::Jwt::EncodeToken.call(user: user).token
    h = { "Authorization" => "Bearer #{token}" }
    h["X-Shop-Id"] = shop_id.to_s if shop_id
    h
  end

  it "rejects assigning a delivery person not linked to the order's shop with 422 DELIVERY_PERSON_NOT_IN_SHOP" do
    patch "/orders/#{order_a.id}",
          params: { order: { delivery_person_user_id: deliverer_b.id } },
          headers: headers_for(master, shop_id: shop_a.id)

    expect(response).to have_http_status(:unprocessable_entity)
    expect(JSON.parse(response.body)["code"]).to eq("DELIVERY_PERSON_NOT_IN_SHOP")
    expect(order_a.reload.delivery_person_user_id).to be_nil
  end

  it "shows only assigned orders with shop details and immediately revokes access on reassignment" do
    patch "/orders/#{order_a.id}",
          params: { order: { delivery_person_user_id: deliverer_a.id } },
          headers: headers_for(master, shop_id: shop_a.id)
    expect(response).to have_http_status(:ok)

    # Deliverer A sees only order_a (no open pool showing unassigned order_b)
    get "/delivery/orders", headers: headers_for(deliverer_a)
    expect(response).to have_http_status(:ok)
    data = JSON.parse(response.body)["data"]
    expect(data.size).to eq(1)
    expect(data.first["id"].to_i).to eq(order_a.id)
    expect(data.first.dig("attributes", "shop")).to include(
      "id" => shop_a.id,
      "name" => "Loja A",
      "slug" => "loja-a",
      "address" => "Rua A, 100",
      "cellphone" => "85999990001"
    )

    # Link deliverer_b to shop_a too, then reassign order_a to deliverer_b
    deliverer_b.shop_memberships.create!(shop: shop_a, role: :delivery_man)
    patch "/orders/#{order_a.id}",
          params: { order: { delivery_person_user_id: deliverer_b.id } },
          headers: headers_for(master, shop_id: shop_a.id)
    expect(response).to have_http_status(:ok)

    # Deliverer A immediately loses access
    get "/delivery/orders", headers: headers_for(deliverer_a)
    expect(JSON.parse(response.body)["data"]).to be_empty

    patch "/delivery/orders/#{order_a.id}",
          params: { order: { status: "left_for_delivery" } },
          headers: headers_for(deliverer_a)
    expect(response).to have_http_status(:unprocessable_entity)

    # Deliverer B now has access
    get "/delivery/orders", headers: headers_for(deliverer_b)
    expect(JSON.parse(response.body)["data"].map { |o| o["id"].to_i }).to eq([ order_a.id ])
  end

  it "allows delivery person access if at least one linked shop is approved and unblocked" do
    deliverer_a.shop_memberships.create!(shop: shop_b, role: :delivery_man)
    shop_a.update!(blocked_at: Time.current, blocked_reason: "Bloqueada", approved: false)

    get "/delivery/orders", headers: headers_for(deliverer_a)
    expect(response).to have_http_status(:ok)
  end
end
