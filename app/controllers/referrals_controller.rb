class ReferralsController < ApplicationController
  def index
    referrals = current_shop.referrals
                            .includes(:shop_billing_config, :monthly_charges)
                            .order(referred_at: :desc)

    render json: {
      referral_code: current_shop.referral_code,
      referral_link: referral_link,
      referrals: referrals.map { |shop| serialize_referral(shop) }
    }
  end

  private

  def referral_link
    "#{ENV.fetch('FRONTEND_URL', 'https://versadelivery.com.br')}/register?ref=#{current_shop.referral_code}"
  end

  def serialize_referral(shop)
    last_charge = shop.monthly_charges.paid.order(reference_year: :desc, reference_month: :desc).first

    {
      id: shop.id,
      name: shop.name,
      approved: shop.approved,
      billing_delinquent: shop.billing_delinquent,
      referred_at: shop.referred_at,
      last_charge_amount: last_charge&.charge_amount,
      last_charge_period: last_charge&.reference_period
    }
  end
end
