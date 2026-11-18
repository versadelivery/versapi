class AddStatementPeriodsToShops < ActiveRecord::Migration[8.0]
  def change
    add_column :shops, :statement_periods, :jsonb, default: [], null: false
  end
end
