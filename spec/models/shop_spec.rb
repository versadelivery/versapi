require "rails_helper"

RSpec.describe Shop, type: :model do
  describe "validations" do
    subject { build(:shop) }

    it { should validate_presence_of(:name) }
    it { should validate_uniqueness_of(:name) }
    it { should validate_presence_of(:cellphone) }
    it { should validate_uniqueness_of(:cellphone).case_insensitive }
  end

  describe "associations" do
    it { should have_many(:users).dependent(:destroy) }
  end

  describe "factory" do
    it "has a valid factory" do
      shop = build(:shop)
      expect(shop).to be_valid
    end
  end

  describe "associations" do
    it { should have_one(:shop_delivery_config).dependent(:destroy) }
    it { should have_one(:shop_payment_config).dependent(:destroy) }
    it { should have_one(:shop_schedule_config).dependent(:destroy) }
    it { should have_many(:cash_registers).dependent(:destroy) }
    it { should have_many(:orders).dependent(:destroy) }
    it { should have_many(:coupons).dependent(:destroy) }
    it { should have_many(:tables).dependent(:destroy) }
    it { should have_many(:table_sessions).dependent(:destroy) }
  end

  describe "scopes" do
    describe ".delinquent" do
      it "returns only delinquent shops" do
        delinquent_shop = create(:shop, billing_delinquent: true)
        non_delinquent = create(:shop)
        expect(Shop.delinquent).to include(delinquent_shop)
        expect(Shop.delinquent).not_to include(non_delinquent)
      end
    end
  end

  describe "#is_closed?" do
    let(:shop) { create(:shop) }

    context "when shop has no schedule config" do
      it "returns true (closed)" do
        expect(shop.is_closed?).to be true
      end
    end

    context "when today is not active in schedule" do
      before do
        day = Time.current.in_time_zone("America/Sao_Paulo").strftime("%A").downcase
        config = shop.create_shop_schedule_config!
        config.update!("#{day}_active" => false)
      end

      it "returns true (closed)" do
        expect(shop.is_closed?).to be true
      end
    end

    context "when open_time or close_time is nil" do
      before do
        day = Time.current.in_time_zone("America/Sao_Paulo").strftime("%A").downcase
        config = shop.create_shop_schedule_config!
        config.update!("#{day}_active" => true, "#{day}_open" => nil, "#{day}_close" => nil)
      end

      it "returns true (closed)" do
        expect(shop.is_closed?).to be true
      end
    end
  end

  describe "#mark_delinquent! and #clear_delinquency!" do
    let(:shop) { create(:shop) }

    it "marks shop as delinquent" do
      shop.mark_delinquent!
      expect(shop.billing_delinquent).to be true
      expect(shop.delinquent_since).to be_present
    end

    it "clears delinquency" do
      shop.mark_delinquent!
      shop.clear_delinquency!
      expect(shop.billing_delinquent).to be false
      expect(shop.delinquent_since).to be_nil
    end
  end

  describe "#can_receive_orders?" do
    let(:shop) { create(:shop) }

    it "returns true when not delinquent" do
      expect(shop.can_receive_orders?).to be true
    end

    it "returns false when delinquent" do
      shop.update!(billing_delinquent: true)
      expect(shop.can_receive_orders?).to be false
    end
  end

  describe "#current_cash_register" do
    let(:shop) { create(:shop) }

    it "returns nil when no open cash register" do
      expect(shop.current_cash_register).to be_nil
    end

    it "returns the open cash register" do
      cash_register = create(:cash_register, shop: shop, closed_at: nil)
      expect(shop.current_cash_register).to eq(cash_register)
    end
  end

  describe "#monthly_revenue" do
    let(:shop) { create(:shop) }

    it "returns sum of paid orders for the month excluding cancelled" do
      paid_order = create(:order, shop: shop, total_price: 100.0, paid_at: Time.current)
      cancelled_order = create(:order, shop: shop, total_price: 50.0, paid_at: Time.current, status: :cancelled)

      revenue = shop.monthly_revenue(Time.current.year, Time.current.month)
      expect(revenue).to eq(100.0)
    end

    it "returns 0 when no paid orders" do
      revenue = shop.monthly_revenue(Time.current.year, Time.current.month)
      expect(revenue).to eq(0)
    end
  end

  describe "#shop_status" do
    let(:shop) { create(:shop) }

    it "returns a hash with is_open, current_time, timezone" do
      status = shop.shop_status
      expect(status).to include(:is_open, :current_time, :timezone)
      expect(status[:timezone]).to eq("America/Sao_Paulo")
    end
  end

  describe "enum catalog_layout" do
    let(:shop) { create(:shop) }

    it "defaults to list layout" do
      expect(shop.catalog_layout).to eq("list")
    end

    it "can be set to grid" do
      shop.update!(catalog_layout: :grid)
      expect(shop.catalog_layout).to eq("grid")
    end
  end
end
