class AddItemAttributesToOrderItem < ActiveRecord::Migration[8.0]
  def change
    add_column :order_items, :catalog_item_id, :bigint
    add_column :order_items, :price, :decimal, precision: 10, scale: 2
    add_column :order_items, :price_with_discount, :decimal, precision: 10, scale: 2
    add_column :order_items, :quantity, :integer
    add_column :order_items, :item_type, :integer
    add_column :order_items, :name, :string
  end
end
