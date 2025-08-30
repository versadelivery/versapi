class CashRegister < ApplicationRecord
  belongs_to :shop

  has_many :cash_register_transactions, dependent: :destroy

  before_create :open_cash_register

  def open_cash_register
    self.opened_at = Time.current
  end

  def close_cash_register
    self.update!(closed_at: Time.current)
  end
end
