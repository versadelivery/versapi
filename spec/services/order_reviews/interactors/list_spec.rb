require "rails_helper"

RSpec.describe OrderReviews::Interactors::List do
  let(:shop) { create(:shop) }
  let(:other_shop) { create(:shop) }

  describe "#call" do
    subject(:service) { described_class.call(shop: shop) }

    context "when shop has reviews" do
      let(:order) { create(:order, shop: shop, status: :delivered) }
      let!(:review) { create(:order_review, order: order, shop: shop) }
      let(:other_order) { create(:order, shop: other_shop, status: :delivered) }
      let!(:other_review) { create(:order_review, order: other_order, shop: other_shop) }

      it "returns only reviews for the shop" do
        expect(service.success?).to be true
        expect(service.order_reviews).to include(review)
        expect(service.order_reviews).not_to include(other_review)
      end
    end

    context "when shop has no reviews" do
      it "returns empty list" do
        expect(service.success?).to be true
        expect(service.order_reviews).to be_empty
      end
    end
  end
end
