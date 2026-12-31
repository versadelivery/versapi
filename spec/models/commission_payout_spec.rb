require "rails_helper"

RSpec.describe CommissionPayout, type: :model do
  describe "associations" do
    it { should belong_to(:group).class_name("ShopGroup") }
    it { should belong_to(:shop).optional }
    it { should have_many(:commissions).dependent(:nullify) }
  end

  describe "validations" do
    it { should validate_presence_of(:total_amount) }
    it { should validate_numericality_of(:total_amount).is_greater_than(0) }
  end

  describe "enums" do
    it { should define_enum_for(:status).with_values(pending: 0, paid: 1) }
  end

  describe "#mark_paid!" do
    let(:payout) { create(:commission_payout) }

    it "marks as paid with timestamp" do
      payout.mark_paid!(notes: "Via PIX", receipt_url: "https://receipt.url")
      payout.reload
      expect(payout).to be_paid
      expect(payout.paid_at).to be_present
      expect(payout.notes).to eq("Via PIX")
      expect(payout.receipt_url).to eq("https://receipt.url")
    end
  end
end
