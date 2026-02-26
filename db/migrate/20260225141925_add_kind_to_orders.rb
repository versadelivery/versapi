class AddKindToOrders < ActiveRecord::Migration[8.0]
  def change
    add_column :orders, :kind, :integer
  end
end
