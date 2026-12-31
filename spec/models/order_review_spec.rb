require "rails_helper"

RSpec.describe OrderReview, type: :model do
  describe "validations" do
    subject { create(:order_review) }

    it { should validate_presence_of(:rating) }
    it { should validate_inclusion_of(:rating).in_range(1..5) }
    it { should validate_uniqueness_of(:order_id) }
  end

  describe "associations" do
    it { should belong_to(:order) }
    it { should belong_to(:shop) }
    it { should belong_to(:customer).optional }
  end

  describe "scopes" do
    it "positive returns reviews with rating >= 4" do
      shop = create(:shop)
      order_good = create(:order, shop: shop, status: :delivered)
      order_bad = create(:order, shop: shop, status: :delivered)

      good_review = create(:order_review, order: order_good, shop: shop, rating: 4)
      create(:order_review, order: order_bad, shop: shop, rating: 2)

      expect(OrderReview.positive).to include(good_review)
      expect(OrderReview.positive.count).to eq(1)
    end
  end
end
