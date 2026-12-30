require "rails_helper"

RSpec.describe OrderAdminChannel, type: :channel do
  let(:shop) { create(:shop, approved: true) }

  def employee(*permissions)
    create(:user, shop: shop, role: :employee, permissions: [ "app.access", *permissions ])
  end

  it "recusa a assinatura sem orders.view" do
    stub_connection current_actor: employee("catalog.manage")

    subscribe initial: "none"

    expect(subscription).to be_rejected
  end

  it "recusa a assinatura de loja não aprovada" do
    shop.update_columns(approved: false)
    stub_connection current_actor: employee("orders.view")

    subscribe initial: "none"

    expect(subscription).to be_rejected
  end

  it "depois do bloqueio recusa nova assinatura e alteração" do
    order = create(:order, shop: shop)
    user = employee("orders.view", "orders.manage")
    stub_connection current_actor: user
    subscribe initial: "none"

    Shops::Interactors::Block.call(shop: Shop.find(shop.id), reason: "Teste")
    subscription.receive({ "event" => "delivered", "data" => { "id" => order.id } })
    expect(transmissions.last).to include("message" => "Acesso negado")

    stub_connection current_actor: User.find(user.id)
    subscribe initial: "none"
    expect(subscription).to be_rejected
  end

  it "quem só vê pedidos assina, mas não altera" do
    order = create(:order, shop: shop)
    stub_connection current_actor: employee("orders.view")
    subscribe initial: "none"
    expect(subscription).to be_confirmed

    subscription.receive({ "event" => "delivered", "data" => { "id" => order.id } })

    expect(transmissions.last).to include("message" => "Acesso negado")
    expect(order.reload.status).to eq("received")
  end
end
