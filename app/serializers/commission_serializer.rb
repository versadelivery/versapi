class CommissionSerializer < ApplicationSerializer
  attributes :id, :reference_month, :reference_year, :base_amount, :amount, :rate, :status, :available_at, :created_at

  attribute :reference_period do |commission|
    commission.reference_period
  end

  attribute :status_description do |commission|
    case commission.status
    when "pending"   then "Em carência"
    when "available" then "Disponível"
    when "paid"      then "Repassado"
    when "reversed"  then "Estornado"
    when "suspended" then "Suspenso"
    end
  end

  attribute :referred_shop do |commission|
    {
      id: commission.referred_shop_id,
      name: commission.referred_shop.name,
      billing_tier: commission.monthly_charge.billing_tier,
      charge_amount: commission.base_amount
    }
  end

  attribute :referrer_shop do |commission|
    {
      id: commission.referrer_shop_id,
      name: commission.referrer_shop.name
    }
  end
end
