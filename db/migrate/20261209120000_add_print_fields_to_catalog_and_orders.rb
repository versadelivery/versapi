class AddPrintFieldsToCatalogAndOrders < ActiveRecord::Migration[8.0]
  def change
    add_column :catalog_items, :print_name, :string
    add_column :order_items, :print_name, :string

    add_column :catalog_item_steps, :description, :text
    add_column :catalog_item_steps, :include_in_print, :boolean, default: true, null: false
    add_column :order_item_steps, :include_in_print, :boolean, default: true, null: false

    add_column :order_items, :requested_weight, :decimal, precision: 10, scale: 3
    add_column :order_items, :requested_weight_total, :boolean, default: false, null: false

    add_column :orders, :change_for, :decimal, precision: 10, scale: 2
  end
end
