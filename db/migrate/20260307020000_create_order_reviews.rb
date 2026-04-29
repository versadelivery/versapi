class CreateOrderReviews < ActiveRecord::Migration[8.0]
  def change
    create_table :order_reviews do |t|
      t.references :order, null: false, foreign_key: true, index: { unique: true }
      t.references :shop, null: false, foreign_key: true
      t.references :customer, foreign_key: true
      t.integer :rating, null: false
      t.text :comment

      t.timestamps
    end

    add_index :order_reviews, [ :shop_id, :rating ]
  end
end
