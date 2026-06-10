require "rails_helper"

RSpec.describe TableSessions::Interactors::List do
  let(:shop) { create(:shop) }
  let(:table) { create(:table, shop: shop) }
  let(:user) { create(:user, shop: shop) }

  let!(:open_session) { create(:table_session, table: table, shop: shop, opened_by: user, status: :open) }
  let!(:closed_session) { create(:table_session, :closed, table: table, shop: shop, opened_by: user, closed_by: user) }

  describe "#call" do
    context "without any filters" do
      subject(:service) { described_class.call(shop: shop, params: {}) }

      it "returns all sessions for the shop" do
        expect(service.success?).to be true
        expect(service.table_sessions).to include(open_session, closed_session)
      end

      it "orders sessions by opened_at desc" do
        expect(service.table_sessions.first).to eq(closed_session)
      end
    end

    context "with status filter" do
      subject(:service) { described_class.call(shop: shop, params: { status: :open }) }

      it "returns only open sessions" do
        expect(service.table_sessions).to include(open_session)
        expect(service.table_sessions).not_to include(closed_session)
      end
    end

    context "with table_id filter" do
      let(:other_table) { create(:table, shop: shop) }
      let!(:other_session) { create(:table_session, table: other_table, shop: shop, opened_by: user) }

      subject(:service) { described_class.call(shop: shop, params: { table_id: table.id }) }

      it "returns only sessions for the specified table" do
        expect(service.table_sessions).to include(open_session, closed_session)
        expect(service.table_sessions).not_to include(other_session)
      end
    end

    context "with start_date filter" do
      let!(:old_session) do
        session = create(:table_session, table: table, shop: shop, opened_by: user)
        session.update_column(:opened_at, 10.days.ago)
        session
      end

      subject(:service) { described_class.call(shop: shop, params: { start_date: 5.days.ago.to_date.to_s }) }

      it "returns only sessions after start_date" do
        expect(service.table_sessions).to include(open_session, closed_session)
        expect(service.table_sessions).not_to include(old_session)
      end
    end

    context "with end_date filter" do
      let!(:future_session) do
        session = create(:table_session, table: table, shop: shop, opened_by: user)
        session.update_column(:opened_at, 5.days.from_now)
        session
      end

      subject(:service) { described_class.call(shop: shop, params: { end_date: 1.day.from_now.to_date.to_s }) }

      it "returns only sessions before end_date" do
        expect(service.table_sessions).to include(open_session, closed_session)
        expect(service.table_sessions).not_to include(future_session)
      end
    end

    context "with both start_date and end_date" do
      subject(:service) do
        described_class.call(shop: shop, params: {
          start_date: 1.day.ago.to_date.to_s,
          end_date: 1.day.from_now.to_date.to_s
        })
      end

      it "returns sessions within the date range" do
        expect(service.success?).to be true
        expect(service.table_sessions).to include(open_session)
      end
    end
  end
end
