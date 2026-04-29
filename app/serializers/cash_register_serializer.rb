class CashRegisterSerializer < ApplicationSerializer
  attributes :id, :opened_at, :closed_at

  attribute :transactions do |object|
    CashRegisterTransactionSerializer.new(object.cash_register_transactions).serializable_hash[:data]
  end
end
