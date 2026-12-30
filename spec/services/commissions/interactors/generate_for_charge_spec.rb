require "rails_helper"

RSpec.describe Commissions::Interactors::GenerateForCharge do
  let(:referrer) { create(:shop, approved: true) }
  let(:referred) { create(:shop, referred_by_shop: referrer, referred_at: 1.month.ago) }
  let(:monthly_charge) do
    create(:monthly_charge, :paid, shop: referred, charge_amount: 59.0, paid_at: Time.current)
  end

  subject(:result) { described_class.call(monthly_charge: monthly_charge) }

  describe "#call" do
    context "when all conditions are met" do
      it "creates a commission" do
        expect { result }.to change(Commission, :count).by(1)
      end

      it "calculates 12% of charge_amount" do
        result
        commission = Commission.last
        expect(commission.amount).to eq(7.08)
        expect(commission.rate).to eq(12.0)
        expect(commission.base_amount).to eq(59.0)
      end

      it "sets available_at to 15 business days from paid_at" do
        result
        commission = Commission.last
        expect(commission.available_at).to be > Date.current + 13.days
        expect(commission.available_at).to be <= Date.current + 22.days
      end

      it "links to the correct shops" do
        result
        commission = Commission.last
        expect(commission.referrer_shop).to eq(referrer)
        expect(commission.referred_shop).to eq(referred)
      end

      it "is idempotent — does not create duplicate for same charge" do
        result
        expect { described_class.call(monthly_charge: monthly_charge) }.not_to change(Commission, :count)
      end
    end

    context "quando o indicador foi incluído depois do cadastro" do
      let(:referred) { create(:shop, referred_by_shop: referrer, referred_at: Time.current.change(usec: 0)) }

      def paid_charge(amount, created_at:, month: Date.current.month)
        create(:monthly_charge, :paid, shop: referred, charge_amount: amount, created_at: created_at,
                                       reference_month: month, paid_at: Time.current)
      end

      def commission_for(charge)
        described_class.call(monthly_charge: charge).commission&.amount
      end

      it "gera só nas mensalidades criadas a partir do indicador" do
        expect(commission_for(paid_charge(69, created_at: referred.referred_at + 1.day, month: 1))).to eq(8.28)
        expect(commission_for(paid_charge(69, created_at: referred.referred_at - 1.second, month: 2))).to be_nil
        expect(commission_for(paid_charge(79, created_at: referred.referred_at, month: 3))).to eq(9.48)
        expect(commission_for(paid_charge(0, created_at: referred.referred_at + 1.day, month: 4))).to be_nil
      end

      it "não recalcula o que já existia ao salvar o indicador" do
        shop = create(:shop)
        create(:monthly_charge, :paid, shop: shop, charge_amount: 69)

        expect { Shops::Interactors::AssignReferrer.call(shop: shop, referrer_shop_id: referrer.id) }
          .not_to change { [ Commission.count, Commission.sum(:amount) ] }
      end

      it "segue igual para indicação antiga sem referred_at" do
        referred.update!(referred_at: nil)

        expect(commission_for(paid_charge(69, created_at: 1.year.ago))).to eq(8.28)
      end

      # V1 e V2 pelos dois caminhos que marcam o pagamento
      { "depois" => [ 1.day, 1 ], "antes" => [ -1.day, 0 ] }.each do |moment, (offset, count)|
        it "webhook, inclusive repetido: mensalidade gerada #{moment} do indicador dá #{count} comissão" do
          charge = create(:monthly_charge, shop: referred, charge_amount: 69, asaas_payment_id: "pay_1",
                                           created_at: referred.referred_at + offset)
          log = AsaasWebhookLog.create!(event_type: "PAYMENT_RECEIVED", asaas_payment_id: "pay_1", status: :received,
                                        payload: { "payment" => { "id" => "pay_1" } })

          expect { 2.times { Billing::Interactors::ProcessAsaasWebhook.call(webhook_log: log) } }.to change(Commission, :count).by(count)
          expect(charge.reload).to be_paid
        end

        it "sincronização: mensalidade gerada #{moment} do indicador dá #{count} comissão" do
          charge = create(:monthly_charge, shop: referred, charge_amount: 69, asaas_payment_id: "pay_1",
                                           created_at: referred.referred_at + offset)
          allow_any_instance_of(Billing::AsaasClient).to receive(:get_payment).and_return({ success: true, data: { status: "RECEIVED" } })

          expect { Billing::Interactors::SyncAsaasPayment.call(monthly_charge: charge) }.to change(Commission, :count).by(count)
        end
      end
    end

    context "when charge is not paid" do
      let(:monthly_charge) { create(:monthly_charge, shop: referred, charge_amount: 59.0) }

      it "does not create commission" do
        expect { result }.not_to change(Commission, :count)
      end
    end

    context "when charge_amount is zero (free tier)" do
      let(:monthly_charge) { create(:monthly_charge, :free, shop: referred) }

      it "does not create commission" do
        expect { result }.not_to change(Commission, :count)
      end
    end

    context "when shop has no referrer" do
      let(:referred) { create(:shop) }

      it "does not create commission" do
        expect { result }.not_to change(Commission, :count)
      end
    end

    context "when shop has commissions_blocked" do
      let(:referred) { create(:shop, referred_by_shop: referrer, commissions_blocked: true) }

      it "does not create commission" do
        expect { result }.not_to change(Commission, :count)
      end
    end
  end
end
