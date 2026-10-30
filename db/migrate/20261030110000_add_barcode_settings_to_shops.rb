class AddBarcodeSettingsToShops < ActiveRecord::Migration[8.0]
  def change
    add_column :shops, :barcode_not_found_action, :integer, default: 0, null: false
    add_column :shops, :scale_label_mode, :integer, default: 0, null: false
  end
end
