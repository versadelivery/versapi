class AddShopToCashRegister < ActiveRecord::Migration[8.0]
  def change
    add_reference :cash_registers, :shop, foreign_key: true, null: false
  end
end
