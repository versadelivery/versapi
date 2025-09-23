class CashRegisterSerializer < ApplicationSerializer
  attributes :id, :opened_at, :closed_at

  attribute :transactions do |object|
    CashRegisterTransactionSerializer.new(object.cash_register_transactions)
  end
end
