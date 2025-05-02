class CreateOrderItemSteps < ActiveRecord::Migration[8.0]
  def change
    create_table :order_item_steps do |t|
      t.references :order_item, null: false, foreign_key: true
      t.references :catalog_item_step, null: false, foreign_key: true
      t.references :catalog_item_step_option, null: false, foreign_key: true
      t.string :name
      t.string :value
      t.timestamps
    end
  end
end
