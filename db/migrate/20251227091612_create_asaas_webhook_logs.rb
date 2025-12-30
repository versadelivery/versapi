class CreateAsaasWebhookLogs < ActiveRecord::Migration[8.0]
  def change
    create_table :asaas_webhook_logs do |t|
      t.string :event_type, null: false
      t.string :asaas_payment_id
      t.jsonb :payload, null: false
      t.integer :status, default: 0
      t.text :error_message

      t.timestamps
    end

    add_index :asaas_webhook_logs, :event_type
    add_index :asaas_webhook_logs, :asaas_payment_id
    add_index :asaas_webhook_logs, :created_at
  end
end
