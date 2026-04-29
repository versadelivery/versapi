class CashRegisterTransactionSerializer < ApplicationSerializer
  attributes :id, :kind, :amount, :description, :created_at
end
