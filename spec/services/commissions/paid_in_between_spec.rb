require "rails_helper"

# A comissão é lida, um repasse a marca como paga e só então o estorno ou o bloqueio grava.
RSpec.describe "Comissão paga no meio do caminho" do
  let(:referred) { create(:shop) }
  let(:referrer) { create(:shop) }
  let!(:commission) { create(:commission, referrer_shop: referrer, referred_shop: referred, status: :available) }
  let(:payout) { create(:commission_payout, shop: referrer) }

  # Paga logo depois da primeira leitura da comissão, como faria outro processo
  def paying_after_first_read
    payout_id = payout.id
    paid = false
    pay = lambda do |*, payload|
      next if paid || !payload[:sql].start_with?('SELECT "commissions".*')

      paid = true
      Commission.where(id: commission.id).update_all(status: Commission.statuses[:paid], commission_payout_id: payout_id)
    end
    ActiveSupport::Notifications.subscribed(pay, "sql.active_record") { yield }
    expect(paid).to be(true)
  end

  it "continua paga e no repasse depois do estorno da mensalidade" do
    charge = MonthlyCharge.find(commission.monthly_charge_id)

    paying_after_first_read { Commissions::Interactors::ReverseForCharge.call(monthly_charge: charge) }

    expect(commission.reload).to have_attributes(status: "paid", commission_payout_id: payout.id)
  end

  it "continua paga e no repasse depois do bloqueio da loja" do
    paying_after_first_read { referred.block_commissions!("Teste") }

    expect(commission.reload).to have_attributes(status: "paid", commission_payout_id: payout.id)
    expect(referred.reload.commissions_blocked).to be(true)
  end

  it "estorna e suspende como antes quando ninguém pagou" do
    other = create(:commission, referrer_shop: referrer, referred_shop: referred, status: :pending)

    Commissions::Interactors::ReverseForCharge.call(monthly_charge: commission.monthly_charge)
    referred.block_commissions!("Teste")

    expect(commission.reload.status).to eq("reversed")
    expect(other.reload.status).to eq("suspended")
  end
end
