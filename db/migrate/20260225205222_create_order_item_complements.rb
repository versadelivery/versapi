class CreateOrderItemComplements < ActiveRecord::Migration[8.0]
  def change
    create_table :order_item_complements do |t|
      t.references :order_item, null: false, foreign_key: true
      t.references :catalog_complement_option, null: false, foreign_key: true

      t.timestamps
    end
  end
end
