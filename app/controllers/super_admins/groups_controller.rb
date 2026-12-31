module SuperAdmins
  class GroupsController < BaseController
    def index
      groups = ShopGroup.includes(:referred_by_group, :masters, :users, :shop_billing_config, shops: [ :shop_working_schedules, :shop_schedule_config ])
                        .order(created_at: :desc)

      now = Date.current
      charges_by_group = MonthlyCharge.for_period(now.year, now.month).index_by(&:group_id)

      render json: {
        data: groups.map { |group| serialize_group(group, charges_by_group[group.id]) }
      }, status: :ok
    end

    private

    def serialize_group(group, current_charge)
      owner = group.main_owner
      ordered_shops = group.shops.sort_by { |s| [ s.display_order, s.id ] }
      approved_any = ordered_shops.any?(&:approved?)

      {
        id: group.id,
        slug: group.slug,
        name: group.name,
        status: group.status,
        billing_delinquent: group.billing_delinquent?,
        delinquent_since: group.delinquent_since,
        referral_code: group.referral_code,
        commissions_blocked: group.commissions_blocked?,
        referred_by_group: group.referred_by_group ? {
          id: group.referred_by_group.id,
          name: group.referred_by_group.name,
          slug: group.referred_by_group.slug
        } : nil,
        owner: owner ? { name: owner.name, email: owner.email, phone: owner.phone } : nil,
        active_shops_count: ordered_shops.count { |s| !s.archived? },
        published_shops_count: ordered_shops.count { |s| s.published? && s.approved? && !s.blocked? },
        current_month_revenue: current_charge ? current_charge.monthly_revenue.to_f : group.monthly_revenue(Date.current.year, Date.current.month).to_f,
        created_at: group.created_at,
        shops: ordered_shops.map do |shop|
          {
            id: shop.id,
            name: shop.name,
            slug: shop.slug,
            status: shop.status,
            approved: shop.approved?,
            approved_at: shop.approved_at,
            blocked: shop.blocked?,
            blocked_at: shop.blocked_at,
            blocked_reason: shop.blocked_reason,
            pending_branch_approval: !shop.approved? && !shop.blocked? && approved_any,
            display_order: shop.display_order,
            address: shop.address,
            cellphone: shop.cellphone,
            created_at: shop.created_at
          }
        end
      }
    end
  end
end
