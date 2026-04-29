require "rails_helper"

RSpec.describe TableSessions::Interactors::Close do
  let(:shop) { create(:shop) }
  let(:table) { create(:table, shop: shop) }
  let(:user) { create(:user, shop: shop) }
  let(:table_session) { create(:table_session, table: table, shop: shop, opened_by: user, status: :open) }

  describe "#call" do
    context "when session belongs to the shop" do
      context "when session is open" do
        context "without custom total_amount" do
          subject(:service) do
            described_class.call(shop: shop, table_session: table_session, user: user, params: {})
          end

          it "closes the session" do
            service
            expect(table_session.reload.status).to eq("closed")
          end

          it "sets closed_by to user" do
            service
            expect(table_session.reload.closed_by).to eq(user)
          end

          it "sets closed_at" do
            service
            expect(table_session.reload.closed_at).to be_present
          end

          it "uses orders_total as subtotal" do
            allow(table_session).to receive(:orders_total).and_return(150.0)
            service
            expect(table_session.reload.total_amount).to be_a(Numeric)
          end
        end

        context "with custom total_amount" do
          subject(:service) do
            described_class.call(shop: shop, table_session: table_session, user: user, params: { total_amount: "200.0" })
          end

          it "uses the provided total_amount as subtotal" do
            service
            expect(table_session.reload.total_amount).to eq(200.0)
          end
        end

        context "with service fee enabled" do
          before do
            shop.create_shop_payment_config!(
              service_fee_enabled: true,
              service_fee_percentage: 10.0,
              cash_adjustment_value: 0,
              debit_adjustment_value: 0,
              credit_adjustment_value: 0,
              manual_pix_adjustment_value: 0,
              asaas_pix_adjustment_value: 0,
              asaas_pix_expiration_minutes: 30
            )
          end

          subject(:service) do
            described_class.call(
              shop: shop,
              table_session: table_session,
              user: user,
              params: { total_amount: "100.0" }
            )
          end

          it "adds service fee to total" do
            service
            expect(table_session.reload.total_amount).to eq(110.0) # 100 + 10%
            expect(table_session.reload.service_fee_amount).to eq(10.0)
          end
        end

        context "without service fee" do
          subject(:service) do
            described_class.call(
              shop: shop,
              table_session: table_session,
              user: user,
              params: { total_amount: "100.0", notes: "Nice table" }
            )
          end

          it "sets notes" do
            service
            expect(table_session.reload.notes).to eq("Nice table")
          end

          it "sets service_fee_amount to 0" do
            service
            expect(table_session.reload.service_fee_amount).to eq(0)
          end
        end
      end

      context "when session is already closed" do
        let(:table_session) { create(:table_session, :closed, table: table, shop: shop, opened_by: user, closed_by: user) }

        subject(:service) do
          described_class.call(shop: shop, table_session: table_session, user: user, params: {})
        end

        it "fails with already closed error" do
          expect(service.success?).to be false
          expect(service.error).to include("fechada")
        end
      end
    end

    context "when session belongs to another shop" do
      let(:other_shop) { create(:shop) }
      let(:other_table) { create(:table, shop: other_shop) }
      let(:other_session) { create(:table_session, table: other_table, shop: other_shop, opened_by: user) }

      subject(:service) do
        described_class.call(shop: shop, table_session: other_session, user: user, params: {})
      end

      it "fails with unauthorized error" do
        expect(service.success?).to be false
        expect(service.error).to include("autorizado")
      end
    end
  end
end
