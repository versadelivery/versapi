require "rails_helper"

RSpec.describe CashRegister, type: :model do
  describe "associations" do
    it { should belong_to(:shop) }
    it { should have_many(:cash_register_transactions).dependent(:destroy) }
  end

  describe "callbacks" do
    it "sets opened_at on create" do
      shop = create(:shop)
      cash_register = shop.cash_registers.create!

      expect(cash_register.opened_at).to be_present
    end
  end

  describe "#close_cash_register" do
    it "sets closed_at" do
      cash_register = create(:cash_register)

      expect(cash_register.closed_at).to be_nil

      cash_register.close_cash_register

      expect(cash_register.closed_at).to be_present
    end
  end
end
