# Observação da entrega separada da observação do pedido. Aditiva: o texto dos pedidos antigos fica onde está.
class AddDeliveryObservationToOrders < ActiveRecord::Migration[8.0]
  def change
    add_column :orders, :delivery_observation, :text
  end
end
