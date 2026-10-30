class AddWeightConfirmedToOrderItems < ActiveRecord::Migration[8.0]
  def change
    add_column :order_items, :weight_confirmed, :boolean, default: false, null: false
  end
end
