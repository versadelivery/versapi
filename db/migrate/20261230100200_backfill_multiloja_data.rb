require "securerandom"

class BackfillMultilojaData < ActiveRecord::Migration[8.0]
  def up
    say_with_time("Backfilling ShopGroups from existing Shops") do
      backfill_shop_groups
    end

    say_with_time("Copying FriendlyId slugs for ShopGroups and scoping Shop slugs") do
      backfill_friendly_id_slugs
    end

    say_with_time("Backfilling Users, GroupMemberships and ShopMemberships") do
      backfill_users_and_memberships
    end

    say_with_time("Backfilling CatalogItems.shop_id and Orders.group_id") do
      backfill_catalog_items_and_orders
    end

    say_with_time("Backfilling Customers and CustomerAddresses (splitting multi-shop customers safely)") do
      backfill_customers_and_addresses
    end

    say_with_time("Backfilling Billing, Charges, Commissions and Reseller Configs") do
      backfill_billing_and_commissions
    end

    say_with_time("Deduplicating shop_delivery_configs if needed") do
      deduplicate_shop_delivery_configs
    end
  end

  def down
    say_with_time("Reversing Multiloja backfill") do
      reverse_friendly_id_slugs
      restore_legacy_shop_ids
      merge_split_customers_for_rollback
      normalize_default_addresses_per_shop

      connection.execute("DELETE FROM group_memberships")
      connection.execute("DELETE FROM shop_memberships")

      connection.execute("UPDATE shop_billing_configs SET group_id = NULL")
      connection.execute("UPDATE monthly_charges SET group_id = NULL")
      connection.execute("UPDATE commissions SET referrer_group_id = NULL, referred_group_id = NULL")
      connection.execute("UPDATE commission_payouts SET group_id = NULL")
      connection.execute("UPDATE shop_reseller_configs SET group_id = NULL")
      connection.execute("UPDATE customer_addresses SET group_id = NULL")
      connection.execute("UPDATE customers SET group_id = NULL")
      connection.execute("UPDATE orders SET group_id = NULL")
      connection.execute("UPDATE catalog_items SET shop_id = NULL")
      connection.execute("UPDATE users SET group_id = NULL")
      connection.execute("UPDATE shops SET group_id = NULL, status = 0, display_order = 0")
      connection.execute("UPDATE shop_groups SET referred_by_group_id = NULL")
      connection.execute("DELETE FROM shop_groups")
    end
  end

  private

  def q(val)
    connection.quote(val)
  end

  def backfill_shop_groups
    shops = connection.select_all(<<~SQL.squish)
      SELECT id, name, slug, approved, billing_delinquent, delinquent_since,
             referral_code, referred_at, commissions_blocked, commissions_blocked_reason,
             commissions_blocked_at, created_at, updated_at
      FROM shops
      WHERE group_id IS NULL
      ORDER BY id ASC
    SQL

    shops.each do |shop|
      shop_id = shop["id"]
      name = shop["name"].presence || "Loja #{shop_id}"
      slug = unique_group_slug(shop["slug"].presence || name.parameterize.presence || "loja-#{shop_id}", shop_id)
      referral_code = unique_group_referral_code(shop["referral_code"])
      status_val = shop["approved"] ? 1 : 0

      group_id = connection.select_value(<<~SQL.squish)
        INSERT INTO shop_groups (
          name, slug, status, billing_delinquent, delinquent_since,
          referral_code, referred_at, commissions_blocked, commissions_blocked_reason,
          commissions_blocked_at, created_at, updated_at
        ) VALUES (
          #{q(name)},
          #{q(slug)},
          0,
          #{q(shop['billing_delinquent'] == true)},
          #{q(shop['delinquent_since'])},
          #{q(referral_code)},
          #{q(shop['referred_at'])},
          #{q(shop['commissions_blocked'] == true)},
          #{q(shop['commissions_blocked_reason'])},
          #{q(shop['commissions_blocked_at'])},
          #{q(shop['created_at'] || Time.current)},
          #{q(shop['updated_at'] || Time.current)}
        )
        RETURNING id
      SQL

      connection.execute(<<~SQL.squish)
        UPDATE shops
        SET group_id = #{group_id},
            status = #{status_val},
            display_order = 0
        WHERE id = #{shop_id}
      SQL
    end

    # Second pass: link referred_by_group_id from shops.referred_by_shop_id
    connection.execute(<<~SQL.squish)
      UPDATE shop_groups g
      SET referred_by_group_id = ref_s.group_id
      FROM shops s
      INNER JOIN shops ref_s ON ref_s.id = s.referred_by_shop_id
      WHERE s.group_id = g.id
        AND s.referred_by_shop_id IS NOT NULL
        AND g.referred_by_group_id IS NULL
        AND ref_s.group_id IS NOT NULL
    SQL
  end

  def unique_group_slug(base_slug, shop_id)
    candidate = base_slug.to_s.downcase.strip
    candidate = "loja-#{shop_id}" if candidate.blank?
    return candidate unless connection.select_value("SELECT 1 FROM shop_groups WHERE slug = #{q(candidate)} LIMIT 1")

    suffix = 2
    loop do
      alt = "#{candidate}-#{suffix}"
      return alt unless connection.select_value("SELECT 1 FROM shop_groups WHERE slug = #{q(alt)} LIMIT 1")

      suffix += 1
    end
  end

  def unique_group_referral_code(preferred)
    code = preferred.to_s.strip.upcase
    if code.present? && !connection.select_value("SELECT 1 FROM shop_groups WHERE referral_code = #{q(code)} LIMIT 1")
      return code
    end

    loop do
      candidate = SecureRandom.alphanumeric(8).upcase
      return candidate unless connection.select_value("SELECT 1 FROM shop_groups WHERE referral_code = #{q(candidate)} LIMIT 1")
    end
  end

  def backfill_friendly_id_slugs
    # Copy historical slugs from Shop to ShopGroup so all legacy /{slug} URLs resolve
    connection.execute(<<~SQL.squish)
      INSERT INTO friendly_id_slugs (slug, sluggable_id, sluggable_type, scope, created_at)
      SELECT f.slug, s.group_id, 'ShopGroup', NULL, COALESCE(f.created_at, NOW())
      FROM friendly_id_slugs f
      INNER JOIN shops s ON s.id = f.sluggable_id
      WHERE f.sluggable_type = 'Shop'
        AND s.group_id IS NOT NULL
        AND NOT EXISTS (
          SELECT 1 FROM friendly_id_slugs existing
          WHERE existing.slug = f.slug
            AND existing.sluggable_type = 'ShopGroup'
            AND existing.scope IS NULL
        )
    SQL

    # Ensure every ShopGroup has its current slug recorded in friendly_id_slugs
    connection.execute(<<~SQL.squish)
      INSERT INTO friendly_id_slugs (slug, sluggable_id, sluggable_type, scope, created_at)
      SELECT g.slug, g.id, 'ShopGroup', NULL, COALESCE(g.created_at, NOW())
      FROM shop_groups g
      WHERE NOT EXISTS (
        SELECT 1 FROM friendly_id_slugs existing
        WHERE existing.slug = g.slug
          AND existing.sluggable_type = 'ShopGroup'
          AND existing.scope IS NULL
      )
    SQL

    # Scope existing Shop slug records to group_id:<id> (FriendlyId::Scoped format)
    connection.execute(<<~SQL.squish)
      UPDATE friendly_id_slugs f
      SET scope = 'group_id:' || s.group_id::text
      FROM shops s
      WHERE f.sluggable_type = 'Shop'
        AND f.sluggable_id = s.id
        AND s.group_id IS NOT NULL
        AND (f.scope IS NULL OR f.scope = '')
    SQL
  end

  def backfill_users_and_memberships
    connection.execute(<<~SQL.squish)
      UPDATE users u
      SET group_id = s.group_id
      FROM shops s
      WHERE u.shop_id = s.id
        AND u.group_id IS NULL
        AND s.group_id IS NOT NULL
    SQL

    # Owners -> GroupMembership (master: 0)
    connection.execute(<<~SQL.squish)
      INSERT INTO group_memberships (user_id, group_id, role, created_at, updated_at)
      SELECT u.id, u.group_id, 0, COALESCE(u.created_at, NOW()), NOW()
      FROM users u
      WHERE u.role = 0
        AND u.group_id IS NOT NULL
      ON CONFLICT (user_id, group_id) DO NOTHING
    SQL

    # Non-owners (manager: 1, employee: 2, delivery_man: 3, external_delivery_man: 4) -> ShopMembership
    connection.execute(<<~SQL.squish)
      INSERT INTO shop_memberships (user_id, shop_id, role, permissions, created_at, updated_at)
      SELECT u.id, u.shop_id, u.role, u.permissions, COALESCE(u.created_at, NOW()), NOW()
      FROM users u
      WHERE u.role IN (1, 2, 3, 4)
        AND u.shop_id IS NOT NULL
      ON CONFLICT (user_id, shop_id) DO NOTHING
    SQL
  end

  def backfill_catalog_items_and_orders
    connection.execute(<<~SQL.squish)
      UPDATE catalog_items ci
      SET shop_id = cg.shop_id
      FROM catalog_groups cg
      WHERE ci.catalog_group_id = cg.id
        AND ci.shop_id IS NULL
    SQL

    connection.execute(<<~SQL.squish)
      UPDATE orders o
      SET group_id = s.group_id
      FROM shops s
      WHERE o.shop_id = s.id
        AND o.group_id IS NULL
    SQL
  end

  def backfill_customers_and_addresses
    # Normalize customer cellphone digits for clean group-level uniqueness
    connection.execute(<<~SQL.squish)
      UPDATE customers
      SET cellphone = NULLIF(regexp_replace(cellphone, '\\D', '', 'g'), '')
      WHERE cellphone IS NOT NULL
    SQL

    default_group_id = connection.select_value("SELECT id FROM shop_groups ORDER BY id ASC LIMIT 1")

    customers = connection.select_all(<<~SQL.squish)
      SELECT id, name, email, cellphone, password_digest, blocked, created_by_shop_id, created_at, updated_at
      FROM customers
      WHERE group_id IS NULL
      ORDER BY id ASC
    SQL

    customers.each do |customer|
      cid = customer["id"]
      group_ids = related_group_ids_for_customer(customer)
      group_ids = [ default_group_id ].compact if group_ids.empty?
      next if group_ids.empty?

      primary_group_id = group_ids.first
      existing_in_primary = find_conflicting_customer(primary_group_id, customer["email"], customer["cellphone"], except_id: cid)

      if existing_in_primary
        reassign_customer_records(from_id: cid, to_id: existing_in_primary, group_id: primary_group_id)
      else
        connection.execute("UPDATE customers SET group_id = #{primary_group_id} WHERE id = #{cid}")
      end

      group_ids[1..].each do |extra_group_id|
        target_id = find_conflicting_customer(extra_group_id, customer["email"], customer["cellphone"])

        unless target_id
          creator_shop_id = customer["created_by_shop_id"]
          if creator_shop_id
            creator_group = connection.select_value("SELECT group_id FROM shops WHERE id = #{creator_shop_id}")
            creator_shop_id = nil unless creator_group.to_i == extra_group_id.to_i
          end

          target_id = connection.select_value(<<~SQL.squish)
            INSERT INTO customers (
              name, email, cellphone, password_digest, blocked,
              created_by_shop_id, group_id, created_at, updated_at
            ) VALUES (
              #{q(customer['name'])},
              #{q(customer['email'])},
              #{q(customer['cellphone'])},
              #{q(customer['password_digest'])},
              #{q(customer['blocked'] == true)},
              #{q(creator_shop_id)},
              #{extra_group_id},
              #{q(customer['created_at'] || Time.current)},
              #{q(customer['updated_at'] || Time.current)}
            )
            RETURNING id
          SQL
        end

        reassign_customer_records(from_id: cid, to_id: target_id, group_id: extra_group_id)
      end

      if existing_in_primary
        connection.execute("DELETE FROM customers WHERE id = #{cid}")
      end
    end

    # Backfill customer_addresses.group_id from shop.group_id (or customer.group_id fallback)
    connection.execute(<<~SQL.squish)
      UPDATE customer_addresses ca
      SET group_id = s.group_id
      FROM shops s
      WHERE ca.shop_id = s.id
        AND ca.group_id IS NULL
        AND s.group_id IS NOT NULL
    SQL

    connection.execute(<<~SQL.squish)
      UPDATE customer_addresses ca
      SET group_id = c.group_id
      FROM customers c
      WHERE ca.customer_id = c.id
        AND ca.group_id IS NULL
        AND c.group_id IS NOT NULL
    SQL

    # Ensure at most one default address per (customer_id, group_id)
    connection.execute(<<~SQL.squish)
      UPDATE customer_addresses ca
      SET is_default = FALSE
      WHERE ca.is_default = TRUE
        AND ca.id NOT IN (
          SELECT DISTINCT ON (customer_id, group_id) id
          FROM customer_addresses
          WHERE is_default = TRUE
          ORDER BY customer_id, group_id, updated_at DESC, id DESC
        )
    SQL
  end

  def related_group_ids_for_customer(customer)
    cid = customer["id"]
    ids = []

    if customer["created_by_shop_id"].present?
      gid = connection.select_value("SELECT group_id FROM shops WHERE id = #{customer['created_by_shop_id']}")
      ids << gid.to_i if gid
    end

    order_gids = connection.select_values("SELECT DISTINCT group_id FROM orders WHERE customer_id = #{cid} AND group_id IS NOT NULL ORDER BY group_id ASC")
    addr_gids = connection.select_values(<<~SQL.squish)
      SELECT DISTINCT s.group_id
      FROM customer_addresses ca
      INNER JOIN shops s ON s.id = ca.shop_id
      WHERE ca.customer_id = #{cid} AND s.group_id IS NOT NULL
      ORDER BY s.group_id ASC
    SQL
    review_gids = connection.select_values(<<~SQL.squish)
      SELECT DISTINCT s.group_id
      FROM order_reviews r
      INNER JOIN shops s ON s.id = r.shop_id
      WHERE r.customer_id = #{cid} AND s.group_id IS NOT NULL
      ORDER BY s.group_id ASC
    SQL

    (ids + order_gids.map(&:to_i) + addr_gids.map(&:to_i) + review_gids.map(&:to_i)).uniq
  end

  def find_conflicting_customer(group_id, email, cellphone, except_id: nil)
    clauses = []
    if email.present?
      clauses << "LOWER(BTRIM(email)) = #{q(email.to_s.strip.downcase)}"
    end
    if cellphone.present?
      clauses << "cellphone = #{q(cellphone.to_s)}"
    end
    return nil if clauses.empty?

    sql = "SELECT id FROM customers WHERE group_id = #{group_id} AND (#{clauses.join(' OR ')})"
    sql += " AND id <> #{except_id}" if except_id
    sql += " ORDER BY id ASC LIMIT 1"
    val = connection.select_value(sql)
    val&.to_i
  end

  def reassign_customer_records(from_id:, to_id:, group_id:)
    connection.execute(<<~SQL.squish)
      UPDATE orders
      SET customer_id = #{to_id}
      WHERE customer_id = #{from_id}
        AND group_id = #{group_id}
    SQL

    connection.execute(<<~SQL.squish)
      UPDATE order_reviews r
      SET customer_id = #{to_id}
      FROM shops s
      WHERE r.shop_id = s.id
        AND r.customer_id = #{from_id}
        AND s.group_id = #{group_id}
    SQL

    connection.execute(<<~SQL.squish)
      UPDATE customer_addresses ca
      SET customer_id = #{to_id},
          group_id = #{group_id}
      FROM shops s
      WHERE ca.shop_id = s.id
        AND ca.customer_id = #{from_id}
        AND s.group_id = #{group_id}
    SQL
  end

  def backfill_billing_and_commissions
    connection.execute(<<~SQL.squish)
      UPDATE shop_billing_configs sbc
      SET group_id = s.group_id
      FROM shops s
      WHERE sbc.shop_id = s.id
        AND sbc.group_id IS NULL
    SQL

    connection.execute(<<~SQL.squish)
      UPDATE monthly_charges mc
      SET group_id = s.group_id
      FROM shops s
      WHERE mc.shop_id = s.id
        AND mc.group_id IS NULL
    SQL

    connection.execute(<<~SQL.squish)
      UPDATE commissions c
      SET referrer_group_id = s.group_id
      FROM shops s
      WHERE c.referrer_shop_id = s.id
        AND c.referrer_group_id IS NULL
    SQL

    connection.execute(<<~SQL.squish)
      UPDATE commissions c
      SET referred_group_id = s.group_id
      FROM shops s
      WHERE c.referred_shop_id = s.id
        AND c.referred_group_id IS NULL
    SQL

    connection.execute(<<~SQL.squish)
      UPDATE commission_payouts cp
      SET group_id = s.group_id
      FROM shops s
      WHERE cp.shop_id = s.id
        AND cp.group_id IS NULL
    SQL

    connection.execute(<<~SQL.squish)
      UPDATE shop_reseller_configs src
      SET group_id = s.group_id
      FROM shops s
      WHERE src.shop_id = s.id
        AND src.group_id IS NULL
    SQL
  end

  def deduplicate_shop_delivery_configs
    connection.execute(<<~SQL.squish)
      DELETE FROM shop_delivery_configs
      WHERE id NOT IN (
        SELECT DISTINCT ON (shop_id) id
        FROM shop_delivery_configs
        ORDER BY shop_id, updated_at DESC, id DESC
      )
    SQL
  end

  def reverse_friendly_id_slugs
    connection.execute("DELETE FROM friendly_id_slugs WHERE sluggable_type = 'ShopGroup'")
    connection.execute(<<~SQL.squish)
      DELETE FROM friendly_id_slugs
      WHERE sluggable_type = 'Shop'
        AND id NOT IN (
          SELECT DISTINCT ON (slug) id
          FROM friendly_id_slugs
          WHERE sluggable_type = 'Shop'
          ORDER BY slug, id ASC
        )
    SQL
    connection.execute("UPDATE friendly_id_slugs SET scope = NULL WHERE sluggable_type = 'Shop'")
  end

  def restore_legacy_shop_ids
    # Ensure shops.referral_code is non-null before rollback
    connection.execute(<<~SQL.squish)
      UPDATE shops s
      SET referral_code = g.referral_code
      FROM shop_groups g
      WHERE s.group_id = g.id
        AND (s.referral_code IS NULL OR s.referral_code = '')
        AND NOT EXISTS (
          SELECT 1 FROM shops other WHERE other.referral_code = g.referral_code AND other.id <> s.id
        )
    SQL

    connection.select_values("SELECT id FROM shops WHERE referral_code IS NULL OR referral_code = ''").each do |sid|
      code = SecureRandom.alphanumeric(8).upcase
      connection.execute("UPDATE shops SET referral_code = #{q(code)} WHERE id = #{sid}")
    end

    connection.execute(<<~SQL.squish)
      UPDATE users u
      SET shop_id = (SELECT s.id FROM shops s WHERE s.group_id = u.group_id ORDER BY s.display_order ASC, s.id ASC LIMIT 1)
      WHERE u.shop_id IS NULL AND u.group_id IS NOT NULL
    SQL

    connection.execute(<<~SQL.squish)
      UPDATE customer_addresses ca
      SET shop_id = (SELECT s.id FROM shops s WHERE s.group_id = ca.group_id ORDER BY s.display_order ASC, s.id ASC LIMIT 1)
      WHERE ca.shop_id IS NULL AND ca.group_id IS NOT NULL
    SQL

    %w[shop_billing_configs monthly_charges commission_payouts shop_reseller_configs].each do |table|
      connection.execute(<<~SQL.squish)
        UPDATE #{table} t
        SET shop_id = (SELECT s.id FROM shops s WHERE s.group_id = t.group_id ORDER BY s.display_order ASC, s.id ASC LIMIT 1)
        WHERE t.shop_id IS NULL AND t.group_id IS NOT NULL
      SQL
    end

    connection.execute(<<~SQL.squish)
      UPDATE commissions c
      SET referrer_shop_id = (SELECT s.id FROM shops s WHERE s.group_id = c.referrer_group_id ORDER BY s.display_order ASC, s.id ASC LIMIT 1)
      WHERE c.referrer_shop_id IS NULL AND c.referrer_group_id IS NOT NULL
    SQL

    connection.execute(<<~SQL.squish)
      UPDATE commissions c
      SET referred_shop_id = (SELECT s.id FROM shops s WHERE s.group_id = c.referred_group_id ORDER BY s.display_order ASC, s.id ASC LIMIT 1)
      WHERE c.referred_shop_id IS NULL AND c.referred_group_id IS NOT NULL
    SQL
  end

  def merge_split_customers_for_rollback
    duplicate_emails = connection.select_values(<<~SQL.squish)
      SELECT LOWER(BTRIM(email))
      FROM customers
      WHERE email IS NOT NULL AND BTRIM(email) <> ''
      GROUP BY LOWER(BTRIM(email))
      HAVING COUNT(*) > 1
    SQL

    duplicate_emails.each do |norm_email|
      ids = connection.select_values(<<~SQL.squish).map(&:to_i)
        SELECT id FROM customers
        WHERE LOWER(BTRIM(email)) = #{q(norm_email)}
        ORDER BY id ASC
      SQL
      keep_id = ids.first
      drop_ids = ids[1..]
      next if drop_ids.empty?

      id_list = drop_ids.join(",")
      connection.execute("UPDATE orders SET customer_id = #{keep_id} WHERE customer_id IN (#{id_list})")
      connection.execute("UPDATE order_reviews SET customer_id = #{keep_id} WHERE customer_id IN (#{id_list})")
      connection.execute("UPDATE customer_addresses SET customer_id = #{keep_id} WHERE customer_id IN (#{id_list})")
      connection.execute("DELETE FROM customers WHERE id IN (#{id_list})")
    end
  end

  def normalize_default_addresses_per_shop
    connection.execute(<<~SQL.squish)
      UPDATE customer_addresses ca
      SET is_default = FALSE
      WHERE ca.is_default = TRUE
        AND ca.id NOT IN (
          SELECT DISTINCT ON (customer_id, shop_id) id
          FROM customer_addresses
          WHERE is_default = TRUE
          ORDER BY customer_id, shop_id, updated_at DESC, id DESC
        )
    SQL
  end
end
