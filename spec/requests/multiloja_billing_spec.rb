require "rails_helper"

RSpec.describe "Multiloja Consolidated Group Billing, Delinquency and Referrals", type: :request do
  let!(:group) { create(:shop_group, name: "Grupo Sabor", slug: "grupo-sabor") }
  let!(:shop_a) { create(:shop, group: group, name: "Sabor Centro", slug: "centro", approved: true, status: :published, cellphone: "85999990001") }
  let!(:shop_b) { create(:shop, group: group, name: "Sabor Sul", slug: "sul", approved: true, status: :published, cellphone: "85999990001") }
  let!(:master) { create(:user, group: group, shop: shop_a, role: :owner) }

  before do
    ShopBillingConfig.create!(
      group: group,
      shop: shop_a,
      document: "11.222.333/0001-81",
      billing_email: "financeiro@gruposabor.com",
      billing_active: true,
      asaas_customer_id: "cus_group_1"
    )
    asaas_client = instance_double(Billing::AsaasClient)
    allow(Billing::AsaasClient).to receive(:new).and_return(asaas_client)
    allow(asaas_client).to receive(:create_payment).and_return(
      { success: true, data: { id: "pay_group_123", invoiceUrl: "https://asaas.test/inv" } }
    )
    allow(asaas_client).to receive(:get_pix_qr_code).and_return(
      { success: true, data: { payload: "000201PIX" } }
    )
  end

  def master_headers(shop_id: shop_a.id)
    { "Authorization" => "Bearer #{Auth::Jwt::EncodeToken.call(user: master).token}", "X-Shop-Id" => shop_id.to_s }
  end

  it "keeps the group in the free tier when combined revenue is <= R$ 799.99" do
    ref_date = Date.new(2026, 5, 15)
    create(:order, shop: shop_a, total_price: 400.0, paid_at: ref_date, status: :delivered, delivered_at: ref_date)
    create(:order, shop: shop_b, total_price: 399.99, paid_at: ref_date, status: :delivered, delivered_at: ref_date)

    result = Billing::Organizers::GenerateCharge.call(group: group, reference_year: 2026, reference_month: 5)

    expect(result).to be_success
    expect(result.monthly_charge.group_id).to eq(group.id)
    expect(result.monthly_charge.monthly_revenue).to eq(799.99)
    expect(result.monthly_charge.billing_tier).to eq("free")
    expect(result.monthly_charge.charge_amount).to eq(0)
    expect(result.monthly_charge.status).to eq("paid")
  end

  it "generates a single consolidated charge when combined revenue crosses R$ 799.99 across branches" do
    ref_date = Date.new(2026, 6, 15)
    create(:order, shop: shop_a, total_price: 500.0, paid_at: ref_date, status: :delivered, delivered_at: ref_date)
    create(:order, shop: shop_b, total_price: 400.0, paid_at: ref_date, status: :delivered, delivered_at: ref_date)

    result = Billing::Organizers::GenerateCharge.call(group: group, reference_year: 2026, reference_month: 6)

    expect(result).to be_success
    expect(MonthlyCharge.where(group: group, reference_year: 2026, reference_month: 6).count).to eq(1)
    expect(result.monthly_charge.monthly_revenue).to eq(900.0)
    expect(result.monthly_charge.billing_tier).to eq("tier_29")
    expect(result.monthly_charge.charge_amount).to eq(39.0)

    get "/monthly_charges", headers: master_headers(shop_id: shop_b.id)
    expect(response).to have_http_status(:ok)
    attrs = JSON.parse(response.body).dig("data", 0, "attributes")
    expect(attrs["group_name"]).to eq("Grupo Sabor")
    expect(attrs["shops_breakdown"]).to contain_exactly(
      include("shop_id" => shop_a.id, "shop_name" => "Sabor Centro", "revenue" => 500.0),
      include("shop_id" => shop_b.id, "shop_name" => "Sabor Sul", "revenue" => 400.0)
    )
  end

  it "enqueues only one charge job per group in GenerateMonthlyChargesJob" do
    expect {
      Billing::GenerateMonthlyChargesJob.perform_now(year: 2026, month: 7)
    }.to have_enqueued_job(Billing::GenerateShopChargeJob).exactly(:once)
  end

  it "blocks order creation on ALL branches when the group is delinquent while keeping catalogs visible" do
    charge = MonthlyCharge.create!(
      group: group,
      shop: shop_a,
      reference_year: 2026,
      reference_month: 4,
      monthly_revenue: 2000.0,
      billing_tier: :tier_29,
      charge_amount: 39.0,
      due_date: 5.days.ago.to_date,
      status: :overdue
    )

    Billing::CheckOverduePaymentsJob.perform_now

    expect(group.reload.billing_delinquent?).to be(true)
    expect(shop_a.reload.billing_delinquent?).to be(true)
    expect(shop_b.reload.billing_delinquent?).to be(true)

    expect(build(:order, shop: shop_a)).not_to be_valid
    expect(build(:order, shop: shop_b)).not_to be_valid

    # Catalog remains publicly visible
    get "/customers/groups/#{group.slug}"
    expect(response).to have_http_status(:ok)
    expect(JSON.parse(response.body).dig("group", "billing_delinquent")).to be(true)

    get "/customers/groups/#{group.slug}/shops/#{shop_b.slug}"
    expect(response).to have_http_status(:ok)

    # Unblocking clears delinquency on all branches
    Billing::Interactors::UnblockShop.call(group: group)
    expect(group.reload.billing_delinquent?).to be(false)
    expect(build(:order, shop: shop_b.reload)).to be_valid
  end

  it "generates commission on the referred group's consolidated monthly charge" do
    referrer_group = create(:shop_group, name: "Indicador Group", slug: "indicador-group")
    create(:shop, group: referrer_group, name: "Indicador", slug: "indicador", approved: true, status: :published)
    group.update!(referred_by_group: referrer_group, referred_at: 1.day.ago)

    charge = MonthlyCharge.create!(
      group: group,
      shop: shop_a,
      reference_year: 2026,
      reference_month: 8,
      monthly_revenue: 5000.0,
      billing_tier: :tier_59,
      charge_amount: 69.0,
      due_date: Date.new(2026, 9, 7),
      status: :paid,
      paid_at: Time.current
    )

    result = Commissions::Interactors::GenerateForCharge.call(monthly_charge: charge)
    expect(result).to be_success
    expect(result.commission.referrer_group_id).to eq(referrer_group.id)
    expect(result.commission.referred_group_id).to eq(group.id)
    expect(result.commission.amount).to eq(8.28)
  end
end
