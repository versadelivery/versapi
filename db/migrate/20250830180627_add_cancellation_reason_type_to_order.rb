class AddCancellationReasonTypeToOrder < ActiveRecord::Migration[8.0]
  def change
    add_column :orders, :cancellation_reason_type, :integer
  end
end
