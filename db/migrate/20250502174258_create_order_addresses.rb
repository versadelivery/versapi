class CreateOrderAddresses < ActiveRecord::Migration[8.0]
  def change
    create_table :order_addresses do |t|
      t.references :order, null: false, foreign_key: true
      t.string :address
      t.string :neighborhood
      t.references :shop_delivery_neighborhood, null: false, foreign_key: true
      t.string :complement
      t.string :reference

      t.timestamps
    end
  end
end
