require "rails_helper"

RSpec.describe FiscalNote, type: :model do
  describe "associations" do
    it { should belong_to(:shop) }
    it { should belong_to(:order) }
  end

  describe "enums" do
    it do
      should define_enum_for(:status).with_values(
        pending: 0, processing: 1, issued: 2, error: 3, cancelled: 4
      )
    end
  end

  describe "scopes" do
    let(:shop) { create(:shop) }

    it ".recent returns notes ordered by created_at desc" do
      order1 = create(:order, shop: shop, created_at: 2.hours.ago)
      order2 = create(:order, shop: shop, created_at: 1.hour.ago)
      note1  = create(:fiscal_note, shop: shop, order: order1, created_at: 2.hours.ago)
      note2  = create(:fiscal_note, shop: shop, order: order2, created_at: 1.hour.ago)
      expect(FiscalNote.recent.first).to eq(note2)
    end
  end

  describe "uniqueness" do
    let(:shop)  { create(:shop) }
    let(:order) { create(:order, shop: shop) }

    it "prevents duplicate fiscal notes for the same order" do
      create(:fiscal_note, shop: shop, order: order)
      duplicate = build(:fiscal_note, shop: shop, order: order)
      expect(duplicate).not_to be_valid
    end
  end
end
