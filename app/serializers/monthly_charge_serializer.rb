class MonthlyChargeSerializer < ApplicationSerializer
  attributes :id, :reference_month, :reference_year, :monthly_revenue,
             :charge_amount, :billing_tier, :status, :due_date, :paid_at,
             :asaas_invoice_url, :asaas_pix_code, :asaas_boleto_url,
             :created_at, :updated_at

  attribute :reference_period do |object|
    object.reference_period
  end

  attribute :is_overdue do |object|
    object.overdue? || (object.pending? && object.due_date < Date.current)
  end

  attribute :days_until_due do |object|
    return nil if object.paid? || object.cancelled?
    (object.due_date - Date.current).to_i
  end

  attribute :tier_description do |object|
    case object.billing_tier
    when "free"     then "Gratuito (ate R$ 799,99)"
    when "tier_39"  then "Starter - R$ 39 (R$ 800 a R$ 2.999,99)"
    when "tier_79"  then "Basico - R$ 79 (R$ 3.000 a R$ 7.999,99)"
    when "tier_129" then "Essencial - R$ 129 (R$ 8.000 a R$ 19.999,99)"
    when "tier_199" then "Profissional - R$ 199 (R$ 20.000 a R$ 49.999,99)"
    when "tier_279" then "Avancado - R$ 279 (R$ 50.000 a R$ 119.999,99)"
    when "tier_349" then "Premium - R$ 349 (acima de R$ 120.000)"
    end
  end

  attribute :status_description do |object|
    case object.status
    when "pending" then "Pendente"
    when "paid" then "Pago"
    when "cancelled" then "Cancelado"
    when "overdue" then "Vencido"
    end
  end
end
