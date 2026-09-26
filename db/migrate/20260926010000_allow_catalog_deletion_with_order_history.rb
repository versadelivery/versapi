class AllowCatalogDeletionWithOrderHistory < ActiveRecord::Migration[8.0]
  def change
    add_index :order_items, :catalog_item_id

    change_column_null :order_item_extras, :catalog_item_extra_id, true
    change_column_null :order_item_prepare_methods, :catalog_item_prepare_method_id, true
    change_column_null :order_item_steps, :catalog_item_step_id, true
    change_column_null :order_item_steps, :catalog_item_step_option_id, true

    remove_foreign_key :order_item_extras, :catalog_item_extras
    add_foreign_key :order_item_extras, :catalog_item_extras, on_delete: :nullify

    remove_foreign_key :order_item_prepare_methods, :catalog_item_prepare_methods
    add_foreign_key :order_item_prepare_methods, :catalog_item_prepare_methods, on_delete: :nullify

    remove_foreign_key :order_item_steps, :catalog_item_steps
    add_foreign_key :order_item_steps, :catalog_item_steps, on_delete: :nullify

    remove_foreign_key :order_item_steps, :catalog_item_step_options
    add_foreign_key :order_item_steps, :catalog_item_step_options, on_delete: :nullify
  end
end
