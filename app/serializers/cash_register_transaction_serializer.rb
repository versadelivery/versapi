class CashRegisterTransactionSerializer < ApplicationSerializer
  attributes :id, :kind, :amount, :description
end
