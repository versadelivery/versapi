class RestoreMissingOrderColumns < ActiveRecord::Migration[8.0]
  def change
    # Adicionar colunas que faltam
    add_column :orders, :cancellation_reason, :text unless column_exists?(:orders, :cancellation_reason)
    add_column :orders, :left_for_delivery_at, :datetime unless column_exists?(:orders, :left_for_delivery_at)
    add_column :orders, :delivered_at, :datetime unless column_exists?(:orders, :delivered_at)

    # Corrigir cancellation_reason_type (adicionar default se não tiver)
    change_column_default :orders, :cancellation_reason_type, from: nil, to: 0

    # Adicionar índices
    add_index :orders, :cancellation_reason_type unless index_exists?(:orders, :cancellation_reason_type)
    add_index :orders, :left_for_delivery_at unless index_exists?(:orders, :left_for_delivery_at)
    add_index :orders, :delivered_at unless index_exists?(:orders, :delivered_at)

    # Adicionar check constraint para o status (se não existir)
    constraint_exists = connection.select_value(
      "SELECT EXISTS(SELECT 1 FROM pg_constraint WHERE conname = 'check_status' AND conrelid = 'orders'::regclass)"
    )
    
    unless constraint_exists == true || constraint_exists == 't'
      add_check_constraint :orders, "status = ANY (ARRAY[0, 1, 2, 3, 4, 5, 6, 7])", name: "check_status"
    end
  end
end
