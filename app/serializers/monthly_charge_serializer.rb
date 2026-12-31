class MonthlyChargeSerializer < ApplicationSerializer
  attributes :id, :group_id, :reference_month, :reference_year, :monthly_revenue,
             :charge_amount, :billing_tier, :status, :due_date, :paid_at,
             :asaas_invoice_url, :asaas_pix_code,
             :created_at, :updated_at

  attribute :group_name do |object|
    object.group&.name || object.shop&.name
  end

  attribute :shops_breakdown do |object|
    group = object.group || object.shop&.group
    group ? group.shops_revenue_breakdown(object.reference_year, object.reference_month) : []
  end

  attribute :reference_period do |object|
    object.reference_period
  end

  attribute :is_overdue do |object|
    object.overdue? || (object.pending? && object.due_date < Date.current)
  end

  attribute :days_until_due do |object|
    next nil if object.paid? || object.cancelled?
    (object.due_date - Date.current).to_i
  end

  attribute :tier_description do |object|
    details = MonthlyCharge.tier_details(object.billing_tier)
    details[:name] == "Verde" ? "Verde - Grátis" : "#{details[:name]} - R$ #{format('%.2f', details[:amount]).tr('.', ',')}/mês"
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
