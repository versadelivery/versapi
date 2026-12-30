require "rails_helper"

RSpec.describe Shops::Interactors::Unblock do
  def blocked_shop(**attributes)
    create(:shop, **attributes).tap { |shop| Shops::Interactors::Block.call(shop: shop, reason: "Teste") }
  end

  it "devolve a aprovada como aprovada, sem e-mail" do
    shop = blocked_shop(approved: true, approved_at: 1.day.ago)
    expect(ShopMailer).not_to receive(:approved)

    expect { described_class.call(shop: shop) }.to have_broadcasted_to("shop_status_#{shop.id}").with(event: "approved")
    expect(shop.reload).to have_attributes(approved: true, blocked_at: nil, blocked_reason: nil)
  end

  it "devolve a pendente como pendente" do
    shop = blocked_shop(approved: false)

    expect { described_class.call(shop: shop) }.to have_broadcasted_to("shop_status_#{shop.id}").with(event: "disapproved")
    expect(shop.reload).to have_attributes(approved: false, blocked_at: nil)
  end

  it "recusa loja que não está bloqueada" do
    shop = create(:shop, approved: false, approved_at: nil)

    expect(described_class.call(shop: shop).error).to eq("Esta loja não está bloqueada.")
  end
end
