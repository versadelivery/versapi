class ReferralsController < ApplicationController
  def index
    referrals = current_group.referrals
                             .includes(:shops, :shop_billing_config, :monthly_charges)
                             .order(referred_at: :desc)

    render json: {
      referral_code: current_group.referral_code,
      referral_link: referral_link,
      referrals: referrals.map { |group| serialize_referral(group) }
    }
  end

  private

  def referral_link
    "#{ENV.fetch('FRONTEND_URL', 'https://versadelivery.com.br')}/register?ref=#{current_group.referral_code}"
  end

  def serialize_referral(group)
    last_charge = group.monthly_charges.paid.order(reference_year: :desc, reference_month: :desc).first

    {
      id: group.id,
      name: group.name,
      approved: group.shops.any?(&:approved?),
      billing_delinquent: group.billing_delinquent?,
      referred_at: group.referred_at,
      last_charge_amount: last_charge&.charge_amount,
      last_charge_period: last_charge&.reference_period
    }
  end
end
