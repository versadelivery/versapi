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
    when "free" then "Gratuito (ate R$ 1.999,99)"
    when "tier_64" then "Basico - R$ 64 (R$ 2.000 a R$ 6.999,99)"
    when "tier_128" then "Intermediario - R$ 128 (R$ 7.000 a R$ 20.999,99)"
    when "tier_192" then "Avancado - R$ 192 (acima de R$ 21.000)"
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
