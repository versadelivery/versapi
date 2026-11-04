require "rails_helper"

RSpec.describe Coupon, type: :model do
  describe "associations" do
    it { should belong_to(:shop) }
  end

  describe "validations" do
    subject { build(:coupon) }

    it { should validate_presence_of(:code) }
    it { should validate_uniqueness_of(:code).scoped_to(:shop_id).case_insensitive }
    it { should validate_presence_of(:value) }
    it { should validate_numericality_of(:value).is_greater_than(0) }
    it { should validate_numericality_of(:minimum_order_value).is_greater_than_or_equal_to(0) }
    it { should validate_numericality_of(:usage_limit).only_integer.is_greater_than(0).allow_nil }
  end

  describe "enums" do
    it { should define_enum_for(:discount_type).with_values(fixed_value: 0, percentage: 1) }
  end

  describe "callbacks" do
    it "upcases code before validation" do
      coupon = build(:coupon, code: "abc123")
      coupon.valid?
      expect(coupon.code).to eq("ABC123")
    end

    it "strips whitespace from code" do
      coupon = build(:coupon, code: " abc123 ")
      coupon.valid?
      expect(coupon.code).to eq("ABC123")
    end
  end

  describe "custom validations" do
    context "percentage value limit" do
      it "is invalid when percentage value exceeds 100" do
        coupon = build(:coupon, :percentage, value: 101)
        expect(coupon).not_to be_valid
        expect(coupon.errors[:value]).to be_present
      end

      it "is valid when percentage value is 100" do
        coupon = build(:coupon, :percentage, value: 100)
        expect(coupon).to be_valid
      end

      it "allows fixed_value above 100" do
        coupon = build(:coupon, discount_type: :fixed_value, value: 200)
        expect(coupon).to be_valid
      end
    end

    context "expires_at after starts_at" do
      it "is invalid when expires_at is before starts_at" do
        coupon = build(:coupon, starts_at: 1.day.from_now, expires_at: 1.day.ago)
        expect(coupon).not_to be_valid
        expect(coupon.errors[:expires_at]).to be_present
      end

      it "is valid when expires_at is after starts_at" do
        coupon = build(:coupon, starts_at: 1.day.from_now, expires_at: 2.days.from_now)
        expect(coupon).to be_valid
      end

      it "is valid when both are nil" do
        coupon = build(:coupon, starts_at: nil, expires_at: nil)
        expect(coupon).to be_valid
      end
    end
  end

  describe "scopes" do
    let(:shop) { create(:shop) }

    describe ".active_only" do
      it "returns only active coupons" do
        active = create(:coupon, shop: shop, active: true)
        create(:coupon, :inactive, shop: shop)

        expect(described_class.active_only).to eq([ active ])
      end
    end

    describe ".valid_now" do
      it "returns coupons within validity period" do
        valid = create(:coupon, shop: shop, starts_at: 1.day.ago, expires_at: 1.day.from_now)
        create(:coupon, :expired, shop: shop)

        expect(described_class.valid_now).to include(valid)
      end

      it "includes coupons with no date restrictions" do
        no_dates = create(:coupon, shop: shop, starts_at: nil, expires_at: nil)

        expect(described_class.valid_now).to include(no_dates)
      end
    end

    describe ".not_exhausted" do
      it "returns coupons that haven't reached usage limit" do
        available = create(:coupon, shop: shop, usage_limit: 10, usage_count: 5)
        create(:coupon, :exhausted, shop: shop)

        expect(described_class.not_exhausted).to include(available)
      end

      it "includes unlimited coupons" do
        unlimited = create(:coupon, :unlimited, shop: shop)

        expect(described_class.not_exhausted).to include(unlimited)
      end
    end
  end

  describe "instance methods" do
    describe "#expired?" do
      it "returns true when expires_at is in the past" do
        coupon = build(:coupon, expires_at: 1.day.ago)
        expect(coupon.expired?).to be true
      end

      it "returns false when expires_at is in the future" do
        coupon = build(:coupon, expires_at: 1.day.from_now)
        expect(coupon.expired?).to be false
      end

      it "returns false when expires_at is nil" do
        coupon = build(:coupon, expires_at: nil)
        expect(coupon.expired?).to be false
      end
    end

    describe "#not_started?" do
      it "returns true when starts_at is in the future" do
        expect(build(:coupon, starts_at: 1.day.from_now).not_started?).to be true
      end

      it "returns false when starts_at is past or nil" do
        expect(build(:coupon, starts_at: 1.day.ago).not_started?).to be false
        expect(build(:coupon, starts_at: nil).not_started?).to be false
      end
    end

    describe "#exhausted?" do
      it "returns true when usage_count reaches usage_limit" do
        coupon = build(:coupon, usage_limit: 5, usage_count: 5)
        expect(coupon.exhausted?).to be true
      end

      it "returns false when usage_count is below usage_limit" do
        coupon = build(:coupon, usage_limit: 5, usage_count: 3)
        expect(coupon.exhausted?).to be false
      end

      it "returns false when usage_limit is nil" do
        coupon = build(:coupon, usage_limit: nil)
        expect(coupon.exhausted?).to be false
      end
    end

    describe "#usable?" do
      it "returns true when active, not expired, and not exhausted" do
        coupon = build(:coupon, active: true, expires_at: 1.day.from_now, usage_limit: 10, usage_count: 0)
        expect(coupon.usable?).to be true
      end

      it "returns false when inactive" do
        coupon = build(:coupon, :inactive)
        expect(coupon.usable?).to be false
      end

      it "returns false when expired" do
        coupon = build(:coupon, :expired)
        expect(coupon.usable?).to be false
      end

      it "returns false when not started" do
        coupon = build(:coupon, :not_started)
        expect(coupon.usable?).to be false
      end

      it "returns false when exhausted" do
        coupon = build(:coupon, :exhausted)
        expect(coupon.usable?).to be false
      end
    end
  end

  describe "factory" do
    it "has a valid factory" do
      expect(build(:coupon)).to be_valid
    end

    it "has a valid percentage trait" do
      expect(build(:coupon, :percentage)).to be_valid
    end
  end
end
