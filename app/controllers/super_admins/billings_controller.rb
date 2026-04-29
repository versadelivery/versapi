module SuperAdmins
  class BillingsController < ApplicationController
    skip_before_action :authenticate_request!

    def index
      charges = MonthlyCharge.includes(shop: :users)
                             .order(reference_year: :desc, reference_month: :desc, created_at: :desc)

      # Filtros opcionais
      charges = charges.where(status: params[:status]) if params[:status].present?
      charges = charges.where(shop_id: params[:shop_id]) if params[:shop_id].present?

      if params[:year].present? && params[:month].present?
        charges = charges.for_period(params[:year].to_i, params[:month].to_i)
      end

      render json: MonthlyChargeAdminSerializer.new(charges)
    end

    def summary
      charges = MonthlyCharge.all
      current_month = Date.current
      current_month_charges = charges.for_period(current_month.year, current_month.month)

      render json: {
        total_charges: charges.count,
        pending_charges: charges.pending.count,
        overdue_charges: charges.overdue.count,
        paid_charges: charges.paid.count,
        total_pending_amount: charges.unpaid.sum(:charge_amount).to_f,
        total_paid_amount: charges.paid.sum(:charge_amount).to_f,
        current_month_revenue: current_month_charges.paid.sum(:charge_amount).to_f,
        delinquent_shops_count: Shop.delinquent.count,
        active_billing_shops_count: Shop.active_billing.count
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
