class AddMinValueFreeDeliveryToShopDeliveryConfigs < ActiveRecord::Migration[8.0]
  def change
    add_column :shop_delivery_configs, :min_value_free_delivery, :float
  end
end
