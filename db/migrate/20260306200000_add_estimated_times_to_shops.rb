class AddEstimatedTimesToShops < ActiveRecord::Migration[8.0]
  def change
    add_column :shops, :estimated_prep_time, :integer, default: 30
    add_column :shops, :estimated_delivery_time, :integer, default: 40
  end
end
