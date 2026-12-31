module SuperAdmins
  class BillingsController < BaseController
    def index
      charges = MonthlyCharge.includes(:shop, group: [ :shops, :masters, :users ])
                             .order(reference_year: :desc, reference_month: :desc, created_at: :desc)

      charges = charges.where(status: params[:status]) if params[:status].present?
      charges = charges.where(group_id: params[:group_id]) if params[:group_id].present?

      if params[:shop_id].present?
        shop = Shop.find_by(id: params[:shop_id])
        charges = shop ? charges.where(group_id: shop.group_id) : charges.none
      end

      if params[:year].present? && params[:month].present?
        charges = charges.for_period(params[:year].to_i, params[:month].to_i)
      end

      render json: MonthlyChargeAdminSerializer.new(charges)
    end

    def summary
      charges = MonthlyCharge.all
      current_month = Date.current
      current_month_charges = charges.for_period(current_month.year, current_month.month)
      delinquent_groups = ShopGroup.delinquent.count
      active_billing_groups = ShopGroup.active_billing.count

      render json: {
        total_charges: charges.count,
        pending_charges: charges.pending.count,
        overdue_charges: charges.overdue.count,
        paid_charges: charges.paid.count,
        total_pending_amount: charges.unpaid.sum(:charge_amount).to_f,
        total_paid_amount: charges.paid.sum(:charge_amount).to_f,
        current_month_revenue: current_month_charges.paid.sum(:charge_amount).to_f,
        delinquent_shops_count: delinquent_groups,
        active_billing_shops_count: active_billing_groups,
        delinquent_groups_count: delinquent_groups,
        active_billing_groups_count: active_billing_groups
      }
    end

    def generate
      year = params[:year]&.to_i || 1.month.ago.year
      month = params[:month]&.to_i || 1.month.ago.month

      Billing::GenerateMonthlyChargesJob.perform_later(year: year, month: month)

      render json: {
        message: "Job de geração de cobranças enfileirado",
        period: "#{month.to_s.rjust(2, '0')}/#{year}"
      }, status: :accepted
    end
  end
end
