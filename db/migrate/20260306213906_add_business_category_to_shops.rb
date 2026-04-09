class AddBusinessCategoryToShops < ActiveRecord::Migration[8.0]
  def change
    add_column :shops, :business_category, :integer, default: 0, null: false
  end
end
