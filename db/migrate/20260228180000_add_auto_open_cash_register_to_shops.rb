class AddAutoOpenCashRegisterToShops < ActiveRecord::Migration[8.0]
  def change
    add_column :shops, :auto_open_cash_register, :boolean, default: false, null: false
    add_column :shops, :auto_open_cash_register_time, :time, null: true
    add_column :shops, :auto_open_cash_register_job_id, :string, null: true
  end
end
