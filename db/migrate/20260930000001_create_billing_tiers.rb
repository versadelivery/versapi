class CreateBillingTiers < ActiveRecord::Migration[8.0]
  def change
    create_table :billing_tiers do |t|
      t.string :key, null: false
      t.string :name, null: false
      t.decimal :min_revenue, precision: 14, scale: 2, null: false
      t.decimal :max_revenue, precision: 14, scale: 2
      t.decimal :amount, precision: 10, scale: 2, null: false
      t.string :color, null: false
      t.integer :position, null: false
      t.timestamps
    end

    add_index :billing_tiers, :key, unique: true
    add_index :billing_tiers, :position, unique: true

    reversible do |direction|
      direction.up do
        BillingTier.reset_column_information
        BillingTier.insert_all!(
          [
            [ "free", "Verde", 0, 799.99, 0, "#16A34A" ],
            [ "tier_29", "Amarelo", 800, 2999.99, 39, "#CA8A04" ],
            [ "tier_59", "Azul", 3000, 7999.99, 69, "#2563EB" ],
            [ "tier_99", "Branco", 8000, 19999.99, 129, "#9CA3AF" ],
            [ "tier_149", "Prata", 20000, 49999.99, 179, "#6B7280" ],
            [ "tier_219", "Ouro", 50000, 119999.99, 229, "#B7791F" ],
            [ "tier_299", "Black", 120000, nil, 299, "#171717" ]
          ].each_with_index.map do |(key, name, min, max, amount, color), position|
            { key: key, name: name, min_revenue: min, max_revenue: max, amount: amount,
              color: color, position: position, created_at: Time.current, updated_at: Time.current }
          end
        )
      end
    end
  end
end
