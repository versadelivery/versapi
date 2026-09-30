class BillingTiersController < ApplicationController
  skip_before_action :authenticate_request!

  def index
    render json: { tiers: serialized_tiers }
  end

  private

  def serialized_tiers
    BillingTier.configuration.map do |tier|
      tier.merge(
        min_revenue: tier[:min_revenue].to_f,
        max_revenue: tier[:max_revenue]&.to_f,
        amount: tier[:amount].to_f
      )
    end
  end
end
