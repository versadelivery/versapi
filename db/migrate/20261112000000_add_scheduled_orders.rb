class AddScheduledOrders < ActiveRecord::Migration[8.0]
  def change
    # Configuração do lojista. Padrão 0 (não permitir): lojas atuais seguem sem agendamento.
    add_column :shops, :scheduling_mode, :integer, default: 0, null: false
    add_column :shops, :scheduling_min_lead_minutes, :integer, default: 30, null: false
    add_column :shops, :scheduling_max_days, :integer, default: 7, null: false
    add_column :shops, :scheduling_slot_minutes, :integer, default: 30, null: false

    # Pedido agendado: scheduled_for (horário combinado), confirmado pelo lojista e liberado (vira pedido normal)
    add_column :orders, :scheduled_for, :datetime
    add_column :orders, :scheduled_confirmed_at, :datetime
    add_column :orders, :scheduled_released_at, :datetime
    add_column :orders, :scheduled_job_id, :string

    add_index :orders, [ :scheduled_for ], where: "scheduled_for IS NOT NULL AND scheduled_released_at IS NULL",
                                           name: "index_orders_on_pending_scheduled_for"
    add_index :orders, [ :shop_id, :scheduled_for ], where: "scheduled_for IS NOT NULL",
                                                     name: "index_orders_on_shop_id_and_scheduled_for"
  end
end
