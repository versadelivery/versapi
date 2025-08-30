class AddCashRegisterTransactionIdToOrder < ActiveRecord::Migration[8.0]
  def change
    add_reference :orders, :cash_register_transaction, foreign_key: true, null: true
  end
end
