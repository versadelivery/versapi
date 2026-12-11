class AddReceiptTemplatesToShopPrinterConfigs < ActiveRecord::Migration[8.0]
  SUMMARY_TEMPLATE = {
    before_items: %w[order_number order_type order_datetime customer_name items_title],
    item_fields: %w[item_name item_quantity item_subtotal item_observation],
    after_items: %w[order_observation footer]
  }.freeze

  COMPLETE_TEMPLATE = {
    before_items: %w[shop_name shop_address shop_document order_number order_datetime delivery_person customer_name customer_phone delivery_address delivery_neighborhood delivery_complement delivery_reference items_title],
    item_fields: %w[item_name item_quantity item_unit_price item_preparation item_assembly item_additions item_observation item_subtotal],
    after_items: %w[order_observation subtotal delivery_fee discount adjustments total payment_method change_for footer]
  }.freeze

  def up
    unless column_exists?(:shop_printer_configs, :summary_template)
      add_column :shop_printer_configs, :summary_template, :jsonb, null: false, default: SUMMARY_TEMPLATE
    end
    unless column_exists?(:shop_printer_configs, :complete_template)
      add_column :shop_printer_configs, :complete_template, :jsonb, null: false, default: COMPLETE_TEMPLATE
    end

    execute <<~SQL
      UPDATE shop_printer_configs
      SET complete_template = jsonb_set(
        complete_template,
        '{before_items}',
        (complete_template->'before_items') - 'shop_document'
      )
      WHERE complete_show_cnpj = false
    SQL

    execute <<~SQL
      UPDATE shop_printer_configs
      SET complete_template = jsonb_set(
        complete_template,
        '{before_items}',
        (complete_template->'before_items') - 'shop_address' - 'delivery_address' - 'delivery_neighborhood' - 'delivery_complement' - 'delivery_reference'
      )
      WHERE complete_show_address = false
    SQL

    execute <<~SQL
      UPDATE shop_printer_configs
      SET complete_template = jsonb_set(
        complete_template,
        '{before_items}',
        (complete_template->'before_items') - 'customer_phone'
      )
      WHERE complete_show_phone = false
    SQL
  end

  def down
    remove_column :shop_printer_configs, :summary_template if column_exists?(:shop_printer_configs, :summary_template)
    remove_column :shop_printer_configs, :complete_template if column_exists?(:shop_printer_configs, :complete_template)
  end
end
