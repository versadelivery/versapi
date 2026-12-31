class CommissionPayoutsController < ApplicationController
  def index
    payouts = current_group.commission_payouts
                           .includes(:commissions)
                           .order(created_at: :desc)

    render json: CommissionPayoutSerializer.new(payouts)
  end
end
