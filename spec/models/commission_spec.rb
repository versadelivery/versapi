require "rails_helper"

RSpec.describe Commission, type: :model do
  describe "associations" do
    it { should belong_to(:referrer_group).class_name("ShopGroup") }
    it { should belong_to(:referred_group).class_name("ShopGroup") }
    it { should belong_to(:referrer_shop).class_name("Shop").optional }
    it { should belong_to(:referred_shop).class_name("Shop").optional }
    it { should belong_to(:monthly_charge) }
    it { should belong_to(:commission_payout).optional }
  end

  describe "validations" do
    subject { create(:commission) }

    it { should validate_presence_of(:reference_month) }
    it { should validate_presence_of(:reference_year) }
    it { should validate_presence_of(:base_amount) }
    it { should validate_presence_of(:rate) }
    it { should validate_presence_of(:amount) }
    it { should validate_presence_of(:available_at) }
    it { should validate_numericality_of(:base_amount).is_greater_than(0) }
    it { should validate_numericality_of(:rate).is_greater_than(0) }
    it { should validate_numericality_of(:amount).is_greater_than(0) }
    it { should validate_inclusion_of(:reference_month).in_range(1..12) }
    it { should validate_uniqueness_of(:monthly_charge_id) }
  end

  describe "enums" do
    it { should define_enum_for(:status).with_values(pending: 0, available: 1, paid: 2, reversed: 3, suspended: 4) }
  end

  describe "scopes" do
    let!(:releasable) { create(:commission, :available, available_at: 1.day.ago) }
    let!(:future) { create(:commission, available_at: 5.days.from_now) }
    let!(:reversed) { create(:commission, :reversed) }

    describe ".releasable" do
      it "returns pending commissions past their available_at date" do
        pending_past = create(:commission, available_at: 1.day.ago)
        expect(Commission.releasable).to include(pending_past)
        expect(Commission.releasable).not_to include(future, reversed)
      end
    end

    describe ".reversible" do
      it "returns pending and available commissions" do
        pending_comm = create(:commission)
        expect(Commission.reversible).to include(pending_comm, releasable)
        expect(Commission.reversible).not_to include(reversed)
      end
    end
  end

  describe "#reference_period" do
    it "formats as MM/YYYY" do
      commission = build(:commission, reference_month: 3, reference_year: 2026)
      expect(commission.reference_period).to eq("03/2026")
    end
  end

  describe "#release!" do
    it "changes status to available" do
      commission = create(:commission)
      commission.release!
      expect(commission.reload).to be_available
    end
  end

  describe "#reverse!" do
    it "changes status to reversed" do
      commission = create(:commission)
      commission.reverse!
      expect(commission.reload).to be_reversed
    end
  end

  describe "#suspend!" do
    it "changes status to suspended" do
      commission = create(:commission)
      commission.suspend!
      expect(commission.reload).to be_suspended
    end
  end
end
