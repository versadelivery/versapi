class AddObservationToOrders < ActiveRecord::Migration[8.0]
  def change
    add_column :orders, :observation, :text
  end
end
