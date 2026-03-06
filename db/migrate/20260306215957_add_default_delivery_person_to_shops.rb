class AddDefaultDeliveryPersonToShops < ActiveRecord::Migration[8.0]
  def change
    add_reference :shops, :default_delivery_person, foreign_key: { to_table: :users }, null: true
  end
end
