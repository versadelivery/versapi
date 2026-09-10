class CommissionPayoutsController < ApplicationController
  def index
    payouts = current_shop.commission_payouts
                          .includes(:commissions)
                          .order(created_at: :desc)

    render json: CommissionPayoutSerializer.new(payouts)
  end
end
