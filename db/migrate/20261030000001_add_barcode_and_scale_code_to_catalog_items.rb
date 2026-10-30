class AddBarcodeAndScaleCodeToCatalogItems < ActiveRecord::Migration[8.0]
  def change
    add_column :catalog_items, :barcode, :string
    add_column :catalog_items, :scale_code, :integer
  end
end
