class AddCreatedByShopToCustomers < ActiveRecord::Migration[8.0]
  def change
    add_column :customers, :created_by_shop_id, :bigint
    add_index :customers, :created_by_shop_id
  end
end
