require "rails_helper"

RSpec.describe Shops::Interactors::LinkReferrer do
  let(:referrer) { create(:shop, approved: true) }
  let(:new_shop) { create(:shop) }

  def call(code)
    described_class.call(shop: new_shop, referral_code: code)
  end

  describe "#call" do
    context "when referral_code is blank" do
      it "succeeds without linking" do
        result = call(nil)
        expect(result.success?).to be true
        expect(new_shop.reload.referred_by_shop).to be_nil
      end
    end

    context "when referral_code does not match any shop" do
      it "succeeds without linking" do
        result = call("INVALID1")
        expect(result.success?).to be true
        expect(new_shop.reload.referred_by_shop).to be_nil
      end
    end

    context "when referral_code matches a non-approved shop" do
      let(:unapproved) { create(:shop, approved: false) }

      it "succeeds without linking" do
        result = call(unapproved.referral_code)
        expect(result.success?).to be true
        expect(new_shop.reload.referred_by_shop).to be_nil
      end
    end

    context "when referral_code matches the shop itself (auto-referral)" do
      it "succeeds without linking" do
        result = call(new_shop.referral_code)
        expect(result.success?).to be true
        expect(new_shop.reload.referred_by_shop).to be_nil
      end
    end

    context "when referral_code matches an approved shop" do
      it "links the referrer and sets referred_at" do
        result = call(referrer.referral_code)
        expect(result.success?).to be true
        new_shop.reload
        expect(new_shop.referred_by_shop).to eq(referrer)
        expect(new_shop.referred_at).to be_present
      end
    end
  end
end
