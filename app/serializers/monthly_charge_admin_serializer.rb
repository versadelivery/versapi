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
    return nil if object.paid? || object.cancelled?
    (object.due_date - Date.current).to_i
  end

  attribute :tier_description do |object|
    case object.billing_tier
    when "free" then "Gratuito"
    when "tier_64" then "Basico - R$ 64"
    when "tier_128" then "Intermediario - R$ 128"
    when "tier_192" then "Avancado - R$ 192"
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

  attribute :shop do |object|
    shop = object.shop
    return nil unless shop

    {
      id: shop.id,
      name: shop.name,
      slug: shop.slug,
      billing_delinquent: shop.billing_delinquent,
      delinquent_since: shop.delinquent_since,
      owner: shop.user ? {
        name: shop.user.name,
        email: shop.user.email
      } : nil
    }
  end
end
