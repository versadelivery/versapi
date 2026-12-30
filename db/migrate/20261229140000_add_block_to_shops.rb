class AddBlockToShops < ActiveRecord::Migration[8.0]
  def change
    add_column :shops, :blocked_at, :datetime
    add_column :shops, :blocked_reason, :text
  end
end
