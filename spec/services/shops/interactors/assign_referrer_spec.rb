require "rails_helper"

RSpec.describe Shops::Interactors::AssignReferrer do
  let(:shop) { create(:shop, approved: true) }
  let(:referrer) { create(:shop, approved: true) }

  def call(id, target = shop)
    described_class.call(shop: target, referrer_shop_id: id)
  end

  it "grava o indicador a partir de agora, sem criar comissão" do
    create(:monthly_charge, :paid, shop: shop)

    expect { call(referrer.id) }.not_to change(Commission, :count)

    expect(shop.reload.referred_by_shop).to eq(referrer)
    expect(shop.referred_at).to be_within(5.seconds).of(Time.current)
    expect(referrer.referrals).to include(shop)
  end

  it "não troca indicador, nem com o objeto desatualizado (clique duplo)" do
    stale = Shop.find(shop.id)
    call(referrer.id)

    expect(call(create(:shop, approved: true).id, stale).error).to eq("Esta loja já tem indicador.")
    expect(shop.reload.referred_by_shop).to eq(referrer)
  end

  it "recusa indicador inválido com a mensagem certa" do
    blocked = create(:shop, approved: true)
    Shops::Interactors::Block.call(shop: blocked, reason: "Teste")
    crossed = create(:shop, approved: true, referred_by_shop: shop)
    not_approved = "Escolha uma loja aprovada como indicadora."

    {
      nil => not_approved,
      0 => not_approved,
      create(:shop, approved: false).id => not_approved,
      blocked.id => not_approved,
      shop.id => "A loja não pode indicar a si mesma.",
      crossed.id => "Esta loja foi indicada por ela: a indicação não pode ser cruzada."
    }.each do |id, message|
      expect(call(id).error).to eq(message)
    end
    expect(shop.reload.referred_by_shop).to be_nil
  end
end
