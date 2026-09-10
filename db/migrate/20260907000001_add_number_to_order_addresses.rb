class AddNumberToOrderAddresses < ActiveRecord::Migration[8.0]
  def change
    add_column :order_addresses, :number, :string
  end
end
