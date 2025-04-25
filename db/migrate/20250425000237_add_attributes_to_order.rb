class AddAttributesToOrder < ActiveRecord::Migration[8.0]
  def change
    add_column :orders, :status, :integer, default: 0
    add_column :orders, :total_price, :decimal, precision: 10, scale: 2
    add_column :orders, :withdrawal, :boolean, default: false

    add_column :orders, :deleted_at, :datetime
    add_index :orders, :deleted_at
  end
end
