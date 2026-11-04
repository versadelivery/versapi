class MonthlyChargesController < ApplicationController
  before_action :set_monthly_charge, only: [ :show ]

  def index
    charges = current_shop.monthly_charges
                          .order(reference_year: :desc, reference_month: :desc)

    render json: MonthlyChargeSerializer.new(charges)
  end

  def show
    render json: MonthlyChargeSerializer.new(@monthly_charge)
  end

  def current
    charge = current_shop.monthly_charges
                         .order(reference_year: :desc, reference_month: :desc)
                         .first

    if charge
      render json: MonthlyChargeSerializer.new(charge)
    else
      render json: { data: nil }
    end
  end

  def summary
    charges = current_shop.monthly_charges

    render json: {
      total_charges: charges.count,
      pending_charges: charges.pending.count,
      overdue_charges: charges.overdue.count,
      total_pending_amount: charges.unpaid.sum(:charge_amount).to_f,
      is_delinquent: current_shop.billing_delinquent?,
      delinquent_since: current_shop.delinquent_since
    }
  end

  private

  def set_monthly_charge
    @monthly_charge = current_shop.monthly_charges.find(params[:id])
  rescue ActiveRecord::RecordNotFound
    render json: { error: "Cobrança não encontrada" }, status: :not_found
  end
end
