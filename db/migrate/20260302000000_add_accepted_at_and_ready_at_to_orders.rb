class AddAcceptedAtAndReadyAtToOrders < ActiveRecord::Migration[8.0]
  def change
    add_column :orders, :accepted_at, :datetime
    add_column :orders, :ready_at, :datetime
  end
end
