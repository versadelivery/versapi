class CreateOrderItemExtras < ActiveRecord::Migration[8.0]
  def change
    create_table :order_item_extras do |t|
      t.references :order_item, null: false, foreign_key: true
      t.references :catalog_item_extra, null: false, foreign_key: true
      t.string :name, null: false
      t.decimal :price, precision: 10, scale: 2, null: false

      t.timestamps
    end
  end
end
