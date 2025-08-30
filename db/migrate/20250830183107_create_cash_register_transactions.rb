class CreateCashRegisterTransactions < ActiveRecord::Migration[8.0]
  def change
    create_table :cash_register_transactions do |t|
      t.references :cash_register, null: false, foreign_key: true
      t.integer :kind
      t.decimal :amount
      t.string :description

      t.timestamps
    end
  end
end
