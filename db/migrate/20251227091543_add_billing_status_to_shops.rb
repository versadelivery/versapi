class AddBillingStatusToShops < ActiveRecord::Migration[8.0]
  def change
    add_column :shops, :billing_delinquent, :boolean, default: false
    add_column :shops, :delinquent_since, :datetime
    add_index :shops, :billing_delinquent
  end
end
