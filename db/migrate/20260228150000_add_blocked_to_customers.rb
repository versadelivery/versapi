class AddBlockedToCustomers < ActiveRecord::Migration[8.0]
  def change
    add_column :customers, :blocked, :boolean, default: false, null: false
  end
end
