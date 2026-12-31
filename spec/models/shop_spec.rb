require "rails_helper"

RSpec.describe Shop, type: :model do
  describe "validations" do
    subject { create(:shop) }

    it { should validate_presence_of(:name) }
    it { should validate_uniqueness_of(:name).scoped_to(:group_id).case_insensitive }
    it { should validate_presence_of(:cellphone) }

    it "allows branches in the same group to share a cellphone" do
      group = create(:shop_group)
      create(:shop, group: group, name: "Unidade 1", slug: "unidade-1", cellphone: "85999990000")
      branch = build(:shop, group: group, name: "Unidade 2", slug: "unidade-2", cellphone: "85999990000")

      expect(branch).to be_valid
    end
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

    # Referral / reseller
    it { should belong_to(:referred_by_shop).class_name("Shop").optional }
    it { should have_many(:referrals).class_name("Shop").with_foreign_key(:referred_by_shop_id).dependent(:nullify) }
    it { should have_many(:earned_commissions).class_name("Commission").with_foreign_key(:referrer_shop_id).dependent(:destroy) }
    it { should have_many(:generated_commissions).class_name("Commission").with_foreign_key(:referred_shop_id).dependent(:destroy) }
    it { should have_many(:commission_payouts).dependent(:destroy) }
    it { should have_one(:shop_reseller_config).dependent(:destroy) }
  end

  describe "referral_code" do
    it "is generated automatically on create" do
      shop = create(:shop)
      expect(shop.referral_code).to be_present
      expect(shop.referral_code.length).to eq(8)
    end

    it "is unique across shops" do
      shop1 = create(:shop)
      shop2 = create(:shop)
      expect(shop1.referral_code).not_to eq(shop2.referral_code)
    end
  end

  describe "#block_commissions!" do
    let(:shop) { create(:shop) }
    let(:referrer) { create(:shop) }
    let(:monthly_charge) { create(:monthly_charge, shop: shop) }

    it "marks shop as blocked and suspends pending commissions" do
      commission = create(:commission, referred_shop: shop, referrer_shop: referrer, monthly_charge: monthly_charge)
      shop.block_commissions!("Taxa de cancelamento elevada")

      expect(shop.reload.commissions_blocked).to be true
      expect(commission.reload).to be_suspended
    end
  end

  describe "#unblock_commissions!" do
    let(:shop) { create(:shop, commissions_blocked: true, commissions_blocked_reason: "Fraude") }

    it "clears the block" do
      shop.unblock_commissions!
      expect(shop.reload.commissions_blocked).to be false
      expect(shop.commissions_blocked_reason).to be_nil
    end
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

    context "when the current time is within today's hours" do
      before do
        day = Time.current.in_time_zone("America/Sao_Paulo").strftime("%A").downcase
        config = shop.create_shop_schedule_config!
        config.update!("#{day}_active" => true, "#{day}_open" => "00:00", "#{day}_close" => "23:59")
      end

      it "returns false (open)" do
        expect(shop.is_closed?).to be false
      end
    end

    context "when the shop closes for lunch" do
      let!(:working_schedule) { shop.shop_working_schedules.create!(name: "Com almoço", active: true) }

      before do
        working_schedule.days.create!(
          day_of_week: 1,
          active: true,
          open: "07:00",
          close: "11:00",
          second_open: "14:00",
          second_close: "17:00"
        )
      end

      it "closes between periods and reopens for the second period" do
        zone = ActiveSupport::TimeZone["America/Sao_Paulo"]

        allow(Time).to receive(:current).and_return(zone.local(2026, 9, 21, 12, 0))
        expect(shop.is_closed?).to be true

        allow(Time).to receive(:current).and_return(zone.local(2026, 9, 21, 15, 0))
        expect(shop.is_closed?).to be false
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

    it "counts a delivered order as billed even when the payment was never confirmed" do
      create(:order, shop: shop, total_price: 80.0, paid_at: nil, status: :delivered, delivered_at: Time.current)
      create(:order, shop: shop, total_price: 30.0, paid_at: nil, status: :cancelled, delivered_at: Time.current)

      expect(shop.monthly_revenue(Time.current.year, Time.current.month)).to eq(80.0)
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

  describe "enum business_category" do
    let(:shop) { create(:shop) }

    it "accepts peixaria" do
      shop.update!(business_category: "peixaria")
      expect(shop.reload.business_category).to eq("peixaria")
      expect(shop).to be_peixaria
    end
  end
end
