require "rails_helper"

RSpec.describe "Super admin: repasse de comissão", type: :request do
  let(:super_admin) { create(:super_admin) }
  let(:shop) { create(:shop, approved: true) }
  let!(:first) { create(:commission, :available, referrer_shop: shop, amount: 7.08) }
  let!(:second) { create(:commission, :available, referrer_shop: shop, amount: 9.48) }

  def bearer(**payload)
    { "Authorization" => "Bearer #{Auth::Jwt::EncodeToken.call(**payload).token}" }
  end

  def admin
    bearer(super_admin: super_admin)
  end

  def json
    JSON.parse(response.body)
  end

  def pay!(params = {}, shop_id: shop.id, headers: admin)
    post "/super_admins/shops/#{shop_id}/payouts", headers: headers, params: params, as: :json
  end

  it "B1: cria o repasse pendente com a soma exata e marca as comissões" do
    pay!

    expect(response).to have_http_status(:created)
    payout = shop.commission_payouts.sole
    expect(payout.total_amount).to eq(BigDecimal("16.56"))
    expect(payout).to be_pending
    expect([ first, second ].map(&:reload)).to all(be_paid.and(have_attributes(commission_payout_id: payout.id)))
  end

  it "B2: só as disponíveis entram" do
    others = %i[pending suspended reversed paid].map do |status|
      create(:commission, *(status == :pending ? [] : [ status ]), referrer_shop: shop)
    end
    before = others.map { |c| [ c.status, c.commission_payout_id ] }

    pay!

    expect(response).to have_http_status(:created)
    expect(json.dig("data", "attributes", "commissions_count")).to eq(2)
    expect(others.map { |c| c.reload && [ c.status, c.commission_payout_id ] }).to eq(before)
  end

  it "B3: não toca na comissão de outra loja, nem mandando o id dela" do
    other = create(:commission, :available)

    pay!({ commission_ids: [ other.id ] })
    expect(response).to have_http_status(:unprocessable_entity)

    pay!
    expect(response).to have_http_status(:created)
    expect(other.reload).to be_available.and(have_attributes(commission_payout_id: nil))
  end

  it "B4: repetir o pedido responde 422 e fica um repasse só" do
    pay!
    pay!

    expect(response).to have_http_status(:unprocessable_entity)
    expect(json["error"]).to eq("Nenhuma comissão disponível para repasse")
    expect(shop.commission_payouts.count).to eq(1)
  end

  it "B6: com um id repassa só aquele" do
    pay!({ commission_ids: [ first.id ] })

    expect(response).to have_http_status(:created)
    expect(shop.commission_payouts.sole.total_amount).to eq(first.amount)
    expect(second.reload).to be_available
  end

  it "B6: com a lista vazia responde 422 e nada é criado" do
    expect { pay!({ commission_ids: [] }) }.not_to change(CommissionPayout, :count)

    expect(response).to have_http_status(:unprocessable_entity)
    expect(first.reload).to be_available
  end

  it "B7: se falhar ao marcar as comissões, nenhum repasse fica gravado" do
    allow_any_instance_of(ActiveRecord::Relation).to receive(:update_all).and_raise(ActiveRecord::StatementInvalid, "falha")

    expect { pay! }.not_to change(CommissionPayout, :count)

    expect(response).to have_http_status(:unprocessable_entity)
    expect(first.reload).to be_available
  end

  it "B8: loja inexistente responde 404" do
    expect { pay!(shop_id: 0) }.not_to change(CommissionPayout, :count)

    expect(response).to have_http_status(:not_found)
  end

  it "B8: recusa sem token e com token de lojista" do
    owner = create(:user, shop: shop)

    expect do
      pay!(headers: {})
      expect(response).to have_http_status(:unauthorized)

      pay!(headers: bearer(user: owner))
      expect(response).to have_http_status(:unauthorized)
    end.not_to change(CommissionPayout, :count)
  end
end
