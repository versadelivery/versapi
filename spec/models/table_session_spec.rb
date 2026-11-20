require "rails_helper"

RSpec.describe TableSession, type: :model do
  describe "associations" do
    it { should belong_to(:table) }
    it { should belong_to(:shop) }
    it { should belong_to(:opened_by).class_name("User").optional }
    it { should belong_to(:closed_by).class_name("User").optional }
  end

  describe "validations" do
    subject { build(:table_session) }

    it { should validate_presence_of(:opened_at) }
    it { should validate_numericality_of(:customer_count).only_integer.is_greater_than(0) }
    it { should validate_numericality_of(:total_amount).is_greater_than_or_equal_to(0) }
  end

  describe "enums" do
    it { should define_enum_for(:status).with_values(open: 0, closed: 1) }
  end

  describe "scopes" do
    let(:shop) { create(:shop) }
    let(:user) { create(:user, shop: shop) }
    let(:table) { create(:table, shop: shop) }

    describe ".active" do
      it "returns only open sessions" do
        open_session = create(:table_session, table: table, shop: shop, opened_by: user)
        create(:table_session, :closed, table: table, shop: shop, opened_by: user)

        expect(described_class.active).to eq([ open_session ])
      end
    end

    describe ".history" do
      it "returns only closed sessions ordered by closed_at desc" do
        create(:table_session, table: table, shop: shop, opened_by: user)
        closed = create(:table_session, :closed, table: table, shop: shop, opened_by: user)

        expect(described_class.history).to eq([ closed ])
      end
    end
  end

  describe "instance methods" do
    describe "#duration_minutes" do
      it "calculates duration for open session" do
        session = build(:table_session, opened_at: 30.minutes.ago)
        expect(session.duration_minutes).to be_within(1).of(30)
      end

      it "calculates duration for closed session" do
        session = build(:table_session,
          opened_at: 2.hours.ago,
          closed_at: 1.hour.ago
        )
        expect(session.duration_minutes).to eq(60)
      end
    end
  end

  describe "factory" do
    it "has a valid factory" do
      expect(build(:table_session)).to be_valid
    end

    it "has a valid closed trait" do
      expect(build(:table_session, :closed)).to be_valid
    end

    it "has a valid with_customer trait" do
      expect(build(:table_session, :with_customer)).to be_valid
    end
  end
end
