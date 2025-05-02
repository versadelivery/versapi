class RemoveUnitOfMeasurement < ActiveRecord::Migration[8.0]
  def change
    remove_column :catalog_items, :unit_of_measurement
  end
end
