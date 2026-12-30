require "rails_helper"

RSpec.describe Shops::Interactors::Block do
  let(:shop) { create(:shop, approved: true, approved_at: 1.month.ago) }

  def call(reason = "Loja falsa", target = shop)
    described_class.call(shop: target, reason: reason)
  end

  it "bloqueia a aprovada, guardando quando foi aprovada" do
    approved_at = shop.approved_at

    expect { call(" Loja falsa ") }.to have_broadcasted_to("shop_status_#{shop.id}").with(event: "blocked")

    expect(shop.reload).to have_attributes(approved: false, blocked_reason: "Loja falsa")
    expect(shop.approved_at).to be_within(1.second).of(approved_at)
    expect(shop).to be_blocked
  end

  it "bloqueia a pendente sem marcar aprovação" do
    pending_shop = create(:shop, approved: false)

    expect(call("Suspeita", pending_shop)).to be_success
    expect(pending_shop.reload).to have_attributes(approved: false, approved_at: nil)
  end

  it "derruba os sockets da equipe" do
    owner = create(:user, shop: shop)
    connection = instance_double(ActionCable::RemoteConnections::RemoteConnection, disconnect: true)
    remote = instance_double(ActionCable::RemoteConnections)
    allow(ActionCable.server).to receive(:remote_connections).and_return(remote)
    expect(remote).to receive(:where).with(current_actor: owner).and_return(connection)

    call
  end

  it "exige motivo de até 300 caracteres" do
    expect(call(nil).error).to eq("Informe o motivo do bloqueio.")
    expect(call("   ").error).to eq("Informe o motivo do bloqueio.")
    expect(call("a" * 301).error).to eq("O motivo deve ter até 300 caracteres.")
    expect(shop.reload).not_to be_blocked
    expect(call("a" * 300)).to be_success
  end

  it "não troca o motivo nem a data ao bloquear de novo, mesmo com o objeto desatualizado" do
    stale = Shop.find(shop.id)
    call("Primeiro")
    blocked_at = shop.reload.blocked_at

    expect(call("Segundo", stale).error).to eq("Esta loja já está bloqueada.")
    expect(shop.reload).to have_attributes(blocked_reason: "Primeiro", blocked_at: blocked_at)
  end

  it "não mexe em comissão bloqueada nem em inadimplência" do
    shop.update!(commissions_blocked: true, billing_delinquent: true)

    call
    Shops::Interactors::Unblock.call(shop: shop)

    expect(shop.reload).to have_attributes(commissions_blocked: true, billing_delinquent: true)
  end

  it "não deixa aprovar uma loja bloqueada" do
    call

    expect(shop.reload.update(approved: true)).to be false
    expect(shop.reload.approved).to be false
  end
end
