require "rails_helper"

RSpec.describe Table, type: :model do
  describe "associations" do
    it { should belong_to(:shop) }
    it { should have_many(:table_sessions).dependent(:destroy) }
  end

  describe "validations" do
    subject { build(:table) }

    it { should validate_presence_of(:number) }
    it { should validate_uniqueness_of(:number).scoped_to(:shop_id) }
    it { should validate_numericality_of(:capacity).only_integer.is_greater_than(0) }
  end

  describe "enums" do
    it { should define_enum_for(:shape).with_values(square: 0, round: 1, rectangle: 2) }
  end

  describe "scopes" do
    let(:shop) { create(:shop) }

    describe ".active_only" do
      it "returns only active tables" do
        active = create(:table, shop: shop, active: true)
        create(:table, :inactive, shop: shop)

        expect(described_class.active_only).to eq([ active ])
      end
    end

    describe ".ordered" do
      it "returns tables ordered by number" do
        table3 = create(:table, shop: shop, number: 3)
        table1 = create(:table, shop: shop, number: 1)
        table2 = create(:table, shop: shop, number: 2)

        expect(described_class.ordered).to eq([ table1, table2, table3 ])
      end
    end
  end

  describe "instance methods" do
    let(:shop) { create(:shop) }
    let(:user) { create(:user, shop: shop) }
    let(:table) { create(:table, shop: shop) }

    describe "#occupied?" do
      it "returns true when table has an open session" do
        create(:table_session, table: table, shop: shop, opened_by: user)
        expect(table.occupied?).to be true
      end

      it "returns false when table has no open session" do
        expect(table.occupied?).to be false
      end

      it "returns false when all sessions are closed" do
        create(:table_session, :closed, table: table, shop: shop, opened_by: user)
        expect(table.occupied?).to be false
      end
    end

    describe "#available?" do
      it "returns true when active and not occupied" do
        expect(table.available?).to be true
      end

      it "returns false when inactive" do
        table = create(:table, :inactive, shop: shop)
        expect(table.available?).to be false
      end

      it "returns false when occupied" do
        create(:table_session, table: table, shop: shop, opened_by: user)
        expect(table.available?).to be false
      end
    end

    describe "#current_session" do
      it "returns the open session" do
        session = create(:table_session, table: table, shop: shop, opened_by: user)
        expect(table.current_session).to eq(session)
      end

      it "returns nil when no open session" do
        expect(table.current_session).to be_nil
      end
    end
  end

  describe "factory" do
    it "has a valid factory" do
      expect(build(:table)).to be_valid
    end

    it "has a valid round trait" do
      expect(build(:table, :round)).to be_valid
    end

    it "has a valid inactive trait" do
      expect(build(:table, :inactive)).to be_valid
    end

    it "has a valid vip trait" do
      expect(build(:table, :vip)).to be_valid
    end
  end
end
