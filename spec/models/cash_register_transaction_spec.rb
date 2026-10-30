require "rails_helper"

RSpec.describe CashRegisterTransaction, type: :model do
  describe "associations" do
    it { should belong_to(:cash_register) }
  end

  describe "enums" do
    it {
      should define_enum_for(:kind).with_values(
        opening: 0,
        manual_entry: 1,
        order_pix: 2,
        order_credit: 3,
        order_debit: 4,
        order_cash: 5,
        order_canceled: 6,
        draw_pix: 7,
        draw_cash: 8,
        order_store_credit: 9,
        order_food_voucher: 10
      )
    }
  end
end
