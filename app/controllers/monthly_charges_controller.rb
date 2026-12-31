class MonthlyChargesController < ApplicationController
  before_action :set_monthly_charge, only: [ :show ]

  def index
    charges = current_group.monthly_charges
                           .includes(group: :shops)
                           .order(reference_year: :desc, reference_month: :desc)

    render json: MonthlyChargeSerializer.new(charges)
  end

  def show
    render json: MonthlyChargeSerializer.new(@monthly_charge)
  end

  def current
    charge = current_group.monthly_charges
                          .includes(group: :shops)
                          .order(reference_year: :desc, reference_month: :desc)
                          .first

    if charge
      render json: MonthlyChargeSerializer.new(charge)
    else
      render json: { data: nil }
    end
  end

  def summary
    charges = current_group.monthly_charges
    now = Date.current

    render json: {
      group_name: current_group.name,
      total_charges: charges.count,
      pending_charges: charges.pending.count,
      overdue_charges: charges.overdue.count,
      total_pending_amount: charges.unpaid.sum(:charge_amount).to_f,
      is_delinquent: current_group.billing_delinquent?,
      delinquent_since: current_group.delinquent_since,
      shops_breakdown: current_group.shops_revenue_breakdown(now.year, now.month)
    }
  end

  private

  def set_monthly_charge
    @monthly_charge = current_group.monthly_charges.find(params[:id])
  rescue ActiveRecord::RecordNotFound
    render json: { error: "Cobrança não encontrada" }, status: :not_found
  end
end
