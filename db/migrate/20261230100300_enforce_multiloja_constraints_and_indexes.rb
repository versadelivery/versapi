class EnforceMultilojaConstraintsAndIndexes < ActiveRecord::Migration[8.0]
  def change
    # NOT NULL constraints on backfilled group/shop links
    change_column_null :shops, :group_id, false
    change_column_null :catalog_items, :shop_id, false
    change_column_null :orders, :group_id, false
    change_column_null :customers, :group_id, false
    change_column_null :customer_addresses, :group_id, false
    change_column_null :users, :group_id, false
    change_column_null :shop_billing_configs, :group_id, false
    change_column_null :monthly_charges, :group_id, false
    change_column_null :commissions, :referrer_group_id, false
    change_column_null :commissions, :referred_group_id, false
    change_column_null :commission_payouts, :group_id, false
    change_column_null :shop_reseller_configs, :group_id, false

    # Scoped uniqueness and performance indexes on shops
    add_index :shops, [ :group_id, :slug ], unique: true, name: "index_shops_on_group_id_and_slug"
    add_index :shops, "group_id, lower(btrim((name)::text))", unique: true, name: "index_shops_on_group_id_and_normalized_name"
    add_index :shops, [ :group_id, :status, :display_order ], name: "index_shops_on_group_status_order"

    # Scoped uniqueness on customers (per group)
    add_index :customers, "group_id, lower(btrim((email)::text))",
              unique: true,
              where: "email IS NOT NULL AND btrim((email)::text) <> ''",
              name: "index_customers_on_group_id_and_normalized_email"
    add_index :customers, [ :group_id, :cellphone ],
              unique: true,
              where: "cellphone IS NOT NULL AND btrim((cellphone)::text) <> ''",
              name: "index_customers_on_group_id_and_cellphone"

    # One default address per (customer, group)
    add_index :customer_addresses, [ :customer_id, :group_id ],
              unique: true,
              where: "is_default",
              name: "index_customer_addresses_one_default_per_group"

    # Billing & commissions unique indexes per group
    add_index :monthly_charges, [ :group_id, :reference_year, :reference_month ],
              unique: true,
              name: "idx_charges_group_period"

    remove_index :shop_billing_configs, :group_id
    add_index :shop_billing_configs, :group_id, unique: true

    remove_index :shop_reseller_configs, :group_id
    add_index :shop_reseller_configs, :group_id, unique: true

    add_index :shop_delivery_configs, :shop_id, unique: true, name: "index_shop_delivery_configs_on_shop_id"

    add_index :commissions, [ :referrer_group_id, :status ], name: "index_commissions_on_referrer_group_id_and_status"

    # Orders per group query indexes
    add_index :orders, [ :group_id, :created_at ], name: "index_orders_on_group_id_and_created_at"
    add_index :orders, [ :group_id, :customer_id ], name: "index_orders_on_group_id_and_customer_id"
  end
end
