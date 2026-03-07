require "rails_helper"

RSpec.describe ShopOrderFlowConfig, type: :model do
  describe "associations" do
    it { should belong_to(:shop) }
  end

  describe "validations" do
    context "with valid statuses" do
      it "accepts a full flow" do
        config = build(:shop_order_flow_config, statuses: %w[received accepted in_preparation ready left_for_delivery delivered])
        expect(config).to be_valid
      end

      it "accepts a minimal flow" do
        config = build(:shop_order_flow_config, statuses: %w[received in_preparation delivered])
        expect(config).to be_valid
      end

      it "accepts a flow without left_for_delivery" do
        config = build(:shop_order_flow_config, statuses: %w[received accepted in_preparation ready delivered])
        expect(config).to be_valid
      end
    end

    context "with invalid statuses" do
      it "rejects unknown statuses" do
        config = build(:shop_order_flow_config, statuses: %w[received foo delivered])
        expect(config).not_to be_valid
        expect(config.errors[:statuses]).to include(/status inválidos/)
      end

      it "rejects duplicate statuses" do
        config = build(:shop_order_flow_config, statuses: %w[received accepted accepted delivered])
        expect(config).not_to be_valid
        expect(config.errors[:statuses]).to include(/duplicados/)
      end

      it "rejects fewer than 3 statuses" do
        config = build(:shop_order_flow_config, statuses: %w[received delivered])
        expect(config).not_to be_valid
        expect(config.errors[:statuses]).to include(/pelo menos 3/)
      end

      it "rejects flow not starting with received" do
        config = build(:shop_order_flow_config, statuses: %w[accepted in_preparation delivered])
        expect(config).not_to be_valid
        expect(config.errors[:statuses]).to include(/começar com/)
      end

      it "rejects flow not ending with delivered" do
        config = build(:shop_order_flow_config, statuses: %w[received accepted ready])
        expect(config).not_to be_valid
        expect(config.errors[:statuses]).to include(/terminar com/)
      end

      it "rejects out-of-order statuses" do
        config = build(:shop_order_flow_config, statuses: %w[received ready in_preparation delivered])
        expect(config).not_to be_valid
        expect(config.errors[:statuses]).to include(/ordem inválida/)
      end
    end
  end

  describe "#next_status" do
    let(:config) { build(:shop_order_flow_config, statuses: %w[received accepted in_preparation ready delivered]) }

    it "returns the next status in the flow" do
      expect(config.next_status("received")).to eq("accepted")
      expect(config.next_status("accepted")).to eq("in_preparation")
      expect(config.next_status("in_preparation")).to eq("ready")
      expect(config.next_status("ready")).to eq("delivered")
    end

    it "returns nil for the last status" do
      expect(config.next_status("delivered")).to be_nil
    end

    it "returns nil for unknown status" do
      expect(config.next_status("unknown")).to be_nil
    end
  end

  describe "#valid_transition?" do
    let(:config) { build(:shop_order_flow_config, statuses: %w[received accepted in_preparation delivered]) }

    it "allows transition to the next status" do
      expect(config.valid_transition?("received", "accepted")).to be true
      expect(config.valid_transition?("accepted", "in_preparation")).to be true
      expect(config.valid_transition?("in_preparation", "delivered")).to be true
    end

    it "rejects skipping statuses" do
      expect(config.valid_transition?("received", "in_preparation")).to be false
    end

    it "rejects going backwards" do
      expect(config.valid_transition?("accepted", "received")).to be false
    end

    it "always allows transition to cancelled" do
      expect(config.valid_transition?("received", "cancelled")).to be true
      expect(config.valid_transition?("accepted", "cancelled")).to be true
      expect(config.valid_transition?("delivered", "cancelled")).to be true
    end
  end
end
