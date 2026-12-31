class CommissionsController < ApplicationController
  def index
    commissions = current_group.earned_commissions
                               .includes(:referred_group, :referred_shop, :monthly_charge)
                               .order(created_at: :desc)

    commissions = commissions.where(status: params[:status]) if params[:status].present?

    if params[:year].present? && params[:month].present?
      commissions = commissions.for_period(params[:year].to_i, params[:month].to_i)
    end

    render json: CommissionSerializer.new(commissions)
  end

  def summary
    earned = current_group.earned_commissions
    referrals = current_group.referrals

    render json: {
      pending_amount: earned.pending.sum(:amount).to_f,
      available_amount: earned.available.sum(:amount).to_f,
      paid_amount: earned.paid.sum(:amount).to_f,
      total_referrals: referrals.count,
      active_referrals: referrals.where(billing_delinquent: false)
                                 .joins(:shops)
                                 .where(shops: { approved: true })
                                 .distinct
                                 .count
    }
  end
end
