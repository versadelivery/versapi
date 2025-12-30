class AddApprovedToShops < ActiveRecord::Migration[8.0]
  def change
    add_column :shops, :approved, :boolean, default: false, null: false
    add_column :shops, :approved_at, :datetime
  end
end
