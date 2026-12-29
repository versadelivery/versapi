require "rails_helper"

RSpec.describe OrdersController, type: :controller do
  let(:zone) { ActiveSupport::TimeZone["America/Sao_Paulo"] }
  let(:shop) { create(:shop, approved: true, scheduling_mode: :delivery_and_pickup) }
  let(:owner) { create(:user, shop: shop) }
  let(:group) { create(:catalog_group, shop: shop) }
  let(:item) { create(:catalog_item, catalog_group: group, price: 20.0, price_with_discount: nil) }
  let(:friday_noon) { zone.local(2026, 11, 13, 12, 0) }
  let!(:config) { create(:shop_delivery_config, :fixed, shop: shop, amount: 5.0) }

  before do
    schedule = create(:shop_working_schedule, :active, shop: shop)
    (0..6).each do |wday|
      create(:shop_working_schedule_day, shop_working_schedule: schedule, day_of_week: wday, active: true, open: "08:00", close: "22:00")
    end
    allow(Time).to receive(:current).and_return(zone.local(2026, 11, 12, 23, 30))
  end

  def sign_in(user)
    # Time.now (não stubado): com o relógio fixo no passado o token do EncodeToken já nascia vencido
    token = JWT.encode({ user_id: user.id, exp: Time.now.to_i + 3600 }, ENV["JWT_SECRET"], "HS256")
    request.headers["Authorization"] = "Bearer #{token}"
  end

  def scheduled_order
    Orders::Organizers::Create.call(
      params: ActionController::Parameters.new(
        shop_id: shop.id, withdrawal: true, payment_method: "cash", customer_name: "Ana", customer_phone: "85999990000",
        scheduled_for: friday_noon.iso8601, items: [ { catalog_item_id: item.id, quantity: 1 } ]
      ).permit!
    ).order
  end

  describe "POST #create with scheduled_for (PDV / panel)" do
    it "creates a scheduled order for the shop even with the shop closed" do
      sign_in(owner)

      post :create, params: { order: { withdrawal: true, payment_method: "cash", customer_name: "Ana", customer_phone: "85999990000",
                                       scheduled_for: friday_noon.iso8601, items: [ { catalog_item_id: item.id, quantity: 1 } ] } }

      expect(response).to have_http_status(:created)
      order = Order.last
      expect(order).to be_scheduled_pending
      expect(order.scheduled_for).to eq(friday_noon)
      expect(order.created_by_user_id).to eq(owner.id)
    end

    it "answers 422 with the reason when the time is not offered" do
      sign_in(owner)

      post :create, params: { order: { withdrawal: true, payment_method: "cash", customer_name: "Ana", customer_phone: "85999990000",
                                       scheduled_for: zone.local(2026, 11, 13, 23, 0).iso8601, items: [ { catalog_item_id: item.id, quantity: 1 } ] } }

      expect(response).to have_http_status(:unprocessable_entity)
      expect(JSON.parse(response.body)["error"]).to include("horário")
    end

    it "lets a visitor schedule from the site checkout (no login)" do
      post :create, params: { order: { shop_id: shop.id, withdrawal: true, payment_method: "cash", customer_name: "Ana",
                                       customer_phone: "85999990000", scheduled_for: friday_noon.iso8601,
                                       items: [ { catalog_item_id: item.id, quantity: 1 } ] } }

      expect(response).to have_http_status(:created)
      expect(Order.last).to be_scheduled_pending
    end
  end

  describe "serialization" do
    it "exposes the scheduling fields to the panel" do
      sign_in(owner)
      order = scheduled_order

      get :show, params: { id: order.id }

      attributes = JSON.parse(response.body)["data"]["attributes"]
      expect(attributes).to include("scheduled_pending" => true, "scheduled_confirmed_at" => nil, "scheduled_released_at" => nil)
      expect(Time.zone.parse(attributes["scheduled_for"])).to eq(friday_noon)
    end

    it "lists scheduled orders in the panel feed" do
      sign_in(owner)
      order = scheduled_order

      get :index, params: { summary: "true" }

      ids = JSON.parse(response.body)["data"].map { |row| row["id"].to_i }
      expect(ids).to include(order.id)
    end
  end

  describe "POST #confirm_scheduled" do
    it "confirms and keeps the order scheduled" do
      sign_in(owner)
      order = scheduled_order

      post :confirm_scheduled, params: { id: order.id }

      expect(response).to have_http_status(:ok)
      expect(order.reload.scheduled_confirmed_at).to be_present
      expect(order).to be_scheduled_pending
    end

    it "refuses an order that is not scheduled" do
      sign_in(owner)
      normal = create(:order, shop: shop)

      post :confirm_scheduled, params: { id: normal.id }

      expect(response).to have_http_status(:unprocessable_entity)
    end

    it "does not touch another shop's order" do
      sign_in(owner)
      other = create(:order, shop: create(:shop), status: :received, scheduled_for: friday_noon)

      post :confirm_scheduled, params: { id: other.id }

      expect(response).to have_http_status(:not_found)
    end
  end

  describe "POST #release_scheduled (release before the time)" do
    it "moves the order into the flow and recalculates" do
      sign_in(owner)
      order = scheduled_order
      item.update!(price: 25.0)

      post :release_scheduled, params: { id: order.id }

      expect(response).to have_http_status(:ok)
      expect(order.reload).to have_attributes(status: "received", total_price: 25)
    end

    it "is safe to press twice" do
      sign_in(owner)
      order = scheduled_order

      2.times { post :release_scheduled, params: { id: order.id } }

      expect(response).to have_http_status(:ok)
      expect(order.reload.status).to eq("received")
    end
  end

  describe "PATCH #update with a status (older clients press Accept on the card)" do
    it "releases the scheduled order instead of failing the flow validation" do
      sign_in(owner)
      order = scheduled_order
      item.update!(price: 30.0)

      patch :update, params: { id: order.id, order: { status: "accepted" } }

      expect(response).to have_http_status(:ok)
      expect(order.reload).to have_attributes(status: "accepted", total_price: 30)
      expect(order.scheduled_released_at).to be_present
    end

    it "still lets the shop cancel a scheduled order" do
      sign_in(owner)
      order = scheduled_order

      patch :update, params: { id: order.id, order: { status: "cancelled" } }

      expect(order.reload.status).to eq("cancelled")
      expect(order.scheduled_released_at).to be_nil
    end
  end

  describe "permissions" do
    let(:attendant) { create(:user, shop: shop, role: :employee, permissions: %w[app.access orders.view orders.manage pdv.manage]) }
    let(:cook_without_manage) { create(:user, shop: shop, role: :employee, permissions: %w[app.access orders.view]) }

    it "lets an employee with orders.manage confirm and release" do
      sign_in(attendant)
      order = scheduled_order

      post :confirm_scheduled, params: { id: order.id }
      expect(response).to have_http_status(:ok)

      post :release_scheduled, params: { id: order.id }
      expect(response).to have_http_status(:ok)
    end

    it "blocks an employee without orders.manage" do
      sign_in(cook_without_manage)
      order = scheduled_order

      post :confirm_scheduled, params: { id: order.id }
      expect(response).to have_http_status(:forbidden)

      post :release_scheduled, params: { id: order.id }
      expect(response).to have_http_status(:forbidden)
    end
  end
end
