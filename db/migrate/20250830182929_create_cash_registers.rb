class CreateCashRegisters < ActiveRecord::Migration[8.0]
  def change
    create_table :cash_registers do |t|
      t.datetime :opened_at
      t.datetime :closed_at

      t.timestamps
    end
  end
end
