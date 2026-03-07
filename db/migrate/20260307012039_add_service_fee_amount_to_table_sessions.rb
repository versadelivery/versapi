class AddServiceFeeAmountToTableSessions < ActiveRecord::Migration[8.0]
  def change
    add_column :table_sessions, :service_fee_amount, :decimal, precision: 10, scale: 2
  end
end
