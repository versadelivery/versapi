class CreateOrderItemPrepareMethods < ActiveRecord::Migration[8.0]
  def change
    create_table :order_item_prepare_methods do |t|
      t.string :name
      t.references :catalog_item_prepare_method, null: false, foreign_key: true
      t.references :order_item, null: false, foreign_key: true

      t.timestamps
    end
  end
end
