class MonthlyChargeAdminSerializer < ApplicationSerializer
  attributes :id, :reference_month, :reference_year, :monthly_revenue,
             :charge_amount, :billing_tier, :status, :due_date, :paid_at,
             :asaas_payment_id, :asaas_invoice_url,
             :created_at, :updated_at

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

  attribute :shop do |object|
    shop = object.shop
    next nil unless shop

    {
      id: shop.id,
      name: shop.name,
      slug: shop.slug,
      billing_delinquent: shop.billing_delinquent,
      delinquent_since: shop.delinquent_since,
      owner: (owner = shop.users.find(&:owner?)) ? {
        name: owner.name,
        email: owner.email
      } : nil
    }
  end
end
