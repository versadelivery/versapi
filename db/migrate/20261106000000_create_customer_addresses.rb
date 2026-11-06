class CreateCustomerAddresses < ActiveRecord::Migration[8.0]
  def change
    create_table :customer_addresses do |t|
      t.references :customer, null: false, foreign_key: true
      t.references :shop, null: false, foreign_key: true
      t.string :address, null: false
      t.string :number
      t.string :neighborhood
      t.references :shop_delivery_neighborhood, foreign_key: true
      t.string :complement
      t.string :reference
      t.decimal :latitude, precision: 10, scale: 7
      t.decimal :longitude, precision: 10, scale: 7
      t.boolean :is_default, null: false, default: false
      t.timestamps
    end

    # no máximo um endereço padrão por cliente em cada loja
    add_index :customer_addresses, [ :customer_id, :shop_id ], unique: true, where: "is_default", name: "index_customer_addresses_one_default"
  end
end
