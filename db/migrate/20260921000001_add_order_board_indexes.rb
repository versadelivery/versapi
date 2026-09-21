class AddOrderBoardIndexes < ActiveRecord::Migration[8.0]
  def change
    add_index :orders, [ :shop_id, :status ]
    add_index :orders, [ :shop_id, :created_at ]
    add_index :orders, [ :shop_id, :updated_at ]
  end
end
