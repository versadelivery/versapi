require "rails_helper"

RSpec.describe "Multiloja ActionCable Channels", type: :channel do
  let!(:group) { create(:shop_group, name: "Rede Cable", slug: "rede-cable") }
  let!(:shop_a) { create(:shop, group: group, name: "Loja A", slug: "loja-a", approved: true, status: :published) }
  let!(:shop_b) { create(:shop, group: group, name: "Loja B", slug: "loja-b", approved: true, status: :published) }
  let!(:master) { create(:user, group: group, shop: shop_a, role: :owner) }
  let!(:manager_a) { create(:user, group: group, shop: shop_a, role: :manager) }

  describe OrderAdminChannel do
    it "allows master to subscribe to shop_b with shop_id param" do
      stub_connection current_actor: master
      subscribe(initial: "none", shop_id: shop_b.id)

      expect(subscription).to be_confirmed
      expect(subscription).to have_stream_from("order_admin_v2_#{shop_b.id}")
    end

    it "rejects manager_a subscribing to shop_b" do
      stub_connection current_actor: manager_a
      subscribe(initial: "none", shop_id: shop_b.id)

      expect(subscription).to be_rejected
    end

    it "allows manager_a to subscribe to own shop_a" do
      stub_connection current_actor: manager_a
      subscribe(initial: "none", shop_id: shop_a.id)

      expect(subscription).to be_confirmed
      expect(subscription).to have_stream_from("order_admin_v2_#{shop_a.id}")
    end
  end

  describe ShopStatusChannel do
    it "allows master on shop_b and rejects manager_a on shop_b" do
      stub_connection current_actor: master
      subscribe(shop_id: shop_b.id)
      expect(subscription).to be_confirmed
      expect(subscription).to have_stream_from("shop_status_#{shop_b.id}")

      stub_connection current_actor: manager_a
      subscribe(shop_id: shop_b.id)
      expect(subscription).to be_rejected
    end
  end
end
