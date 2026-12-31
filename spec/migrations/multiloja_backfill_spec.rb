require "rails_helper"
require Rails.root.join("db/migrate/20261230100200_backfill_multiloja_data")
require Rails.root.join("db/migrate/20261230100300_enforce_multiloja_constraints_and_indexes")

RSpec.describe BackfillMultilojaData do
  def silent_migration(klass)
    m = klass.new
    m.verbose = false if m.respond_to?(:verbose=)
    m
  end

  it "safely backfills groups, memberships, slugs, items, orders, billing and splits multi-shop customers idempotently" do
    conn = ActiveRecord::Base.connection

    # Relax constraints inside the RSpec transaction (Postgres supports transactional DDL)
    silent_migration(EnforceMultilojaConstraintsAndIndexes).migrate(:down)

    now = conn.quote(Time.current)

    shop1_id = conn.select_value(<<~SQL.squish).to_i
      INSERT INTO shops (name, cellphone, slug, approved, referral_code, created_at, updated_at)
      VALUES ('Pizzaria Alfa', '85999991111', 'pizzaria-alfa', TRUE, 'REFALFA1', #{now}, #{now})
      RETURNING id
    SQL
    shop2_id = conn.select_value(<<~SQL.squish).to_i
      INSERT INTO shops (name, cellphone, slug, approved, referral_code, referred_by_shop_id, referred_at, created_at, updated_at)
      VALUES ('Hamburgueria Beta', '85999992222', 'hamburgueria-beta', FALSE, 'REFBETA2', #{shop1_id}, #{now}, #{now}, #{now})
      RETURNING id
    SQL

    # Historical FriendlyId slugs
    conn.execute("INSERT INTO friendly_id_slugs (slug, sluggable_id, sluggable_type, created_at) VALUES ('pizzaria-alfa-old', #{shop1_id}, 'Shop', #{now})")
    conn.execute("INSERT INTO friendly_id_slugs (slug, sluggable_id, sluggable_type, created_at) VALUES ('pizzaria-alfa', #{shop1_id}, 'Shop', #{now})")

    # Owner and employee
    owner_id = conn.select_value(<<~SQL.squish).to_i
      INSERT INTO users (name, email, password_digest, role, shop_id, created_at, updated_at)
      VALUES ('Dono Alfa', 'dono.alfa@test.com', 'hash', 0, #{shop1_id}, #{now}, #{now})
      RETURNING id
    SQL
    emp_id = conn.select_value(<<~SQL.squish).to_i
      INSERT INTO users (name, email, password_digest, role, shop_id, permissions, created_at, updated_at)
      VALUES ('Func Alfa', 'func.alfa@test.com', 'hash', 2, #{shop1_id}, '["app.access","orders.view"]', #{now}, #{now})
      RETURNING id
    SQL

    # Catalog group + item without shop_id
    cg_id = conn.select_value(<<~SQL.squish).to_i
      INSERT INTO catalog_groups (name, shop_id, created_at, updated_at)
      VALUES ('Pizzas', #{shop1_id}, #{now}, #{now})
      RETURNING id
    SQL
    ci_id = conn.select_value(<<~SQL.squish).to_i
      INSERT INTO catalog_items (name, item_type, price, catalog_group_id, created_at, updated_at)
      VALUES ('Mussarela', 0, 35.0, #{cg_id}, #{now}, #{now})
      RETURNING id
    SQL

    # One legacy customer who ordered from BOTH shops
    cust_id = conn.select_value(<<~SQL.squish).to_i
      INSERT INTO customers (name, email, cellphone, password_digest, blocked, created_at, updated_at)
      VALUES ('Cliente Multi', 'multi@test.com', '(85) 98888-7777', 'hash', FALSE, #{now}, #{now})
      RETURNING id
    SQL

    order1_id = conn.select_value(<<~SQL.squish).to_i
      INSERT INTO orders (customer_id, shop_id, status, total_price, created_at, updated_at)
      VALUES (#{cust_id}, #{shop1_id}, 6, 50.0, #{now}, #{now})
      RETURNING id
    SQL
    order2_id = conn.select_value(<<~SQL.squish).to_i
      INSERT INTO orders (customer_id, shop_id, status, total_price, created_at, updated_at)
      VALUES (#{cust_id}, #{shop2_id}, 6, 60.0, #{now}, #{now})
      RETURNING id
    SQL

    conn.execute("INSERT INTO customer_addresses (customer_id, shop_id, address, is_default, created_at, updated_at) VALUES (#{cust_id}, #{shop1_id}, 'Rua 1', TRUE, #{now}, #{now})")
    conn.execute("INSERT INTO customer_addresses (customer_id, shop_id, address, is_default, created_at, updated_at) VALUES (#{cust_id}, #{shop2_id}, 'Rua 2', TRUE, #{now}, #{now})")

    conn.execute("INSERT INTO order_reviews (order_id, shop_id, customer_id, rating, created_at, updated_at) VALUES (#{order1_id}, #{shop1_id}, #{cust_id}, 5, #{now}, #{now})")
    conn.execute("INSERT INTO order_reviews (order_id, shop_id, customer_id, rating, created_at, updated_at) VALUES (#{order2_id}, #{shop2_id}, #{cust_id}, 4, #{now}, #{now})")

    conn.execute("INSERT INTO monthly_charges (shop_id, reference_month, reference_year, monthly_revenue, charge_amount, billing_tier, status, due_date, created_at, updated_at) VALUES (#{shop1_id}, 5, 2026, 2000, 39, 1, 0, '2026-06-07', #{now}, #{now})")

    # Run backfill
    silent_migration(described_class).up

    # Re-run backfill to verify idempotency
    groups_before = ShopGroup.count
    customers_before = Customer.count
    silent_migration(described_class).up
    expect(ShopGroup.count).to eq(groups_before)
    expect(Customer.count).to eq(customers_before)

    # Re-enforce constraints (verifies zero NULLs and zero unique index violations!)
    expect { silent_migration(EnforceMultilojaConstraintsAndIndexes).migrate(:up) }.not_to raise_error

    s1 = Shop.find(shop1_id)
    s2 = Shop.find(shop2_id)
    expect(s1.group_id).not_to eq(s2.group_id)
    expect(s1.status).to eq("published")
    expect(s2.status).to eq("draft")
    expect(s2.group.referred_by_group_id).to eq(s1.group_id)

    # Historical slug copied to ShopGroup
    expect(ShopGroup.friendly.find("pizzaria-alfa-old")).to eq(s1.group)

    # Memberships
    expect(GroupMembership.exists?(user_id: owner_id, group_id: s1.group_id, role: :master)).to be(true)
    expect(ShopMembership.exists?(user_id: emp_id, shop_id: shop1_id, role: :employee)).to be(true)

    # CatalogItem & Order & Charge backfilled
    expect(CatalogItem.find(ci_id).shop_id).to eq(shop1_id)
    o1 = Order.find(order1_id)
    o2 = Order.find(order2_id)
    expect(o1.group_id).to eq(s1.group_id)
    expect(o2.group_id).to eq(s2.group_id)

    # Multi-shop customer split cleanly into 2 distinct group-scoped records
    expect(o1.customer_id).not_to eq(o2.customer_id)
    expect(o1.customer.group_id).to eq(s1.group_id)
    expect(o2.customer.group_id).to eq(s2.group_id)
    expect(o1.customer.cellphone).to eq("85988887777")
    expect(o2.customer.cellphone).to eq("85988887777")
    expect(OrderReview.find_by(order_id: order1_id).customer_id).to eq(o1.customer_id)
    expect(OrderReview.find_by(order_id: order2_id).customer_id).to eq(o2.customer_id)
    expect(CustomerAddress.find_by(shop_id: shop1_id).customer_id).to eq(o1.customer_id)
    expect(CustomerAddress.find_by(shop_id: shop2_id).customer_id).to eq(o2.customer_id)
    expect(MonthlyCharge.find_by(shop_id: shop1_id).group_id).to eq(s1.group_id)
  end
end
