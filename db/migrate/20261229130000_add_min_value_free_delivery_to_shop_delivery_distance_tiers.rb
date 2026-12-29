# Frete grátis por faixa de km. Aditiva: faixa sem valor segue a "Taxa Gratuita" geral da loja.
class AddMinValueFreeDeliveryToShopDeliveryDistanceTiers < ActiveRecord::Migration[8.0]
  def change
    add_column :shop_delivery_distance_tiers, :min_value_free_delivery, :decimal, precision: 10, scale: 2
  end
end
