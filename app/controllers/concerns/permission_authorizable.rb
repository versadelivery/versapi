module PermissionAuthorizable
  extend ActiveSupport::Concern

  private

  def authorize_permission!
    permission = required_permission_for_request
    return if permission.blank?
    return if current_user.nil?
    return if current_user.owner?
    return if current_user.can?(permission)

    render json: {
      error: "Acesso negado",
      code: "PERMISSION_DENIED"
    }, status: :forbidden
  end

  def required_permission_for_request
    controller = controller_path
    action = action_name.to_sym

    return nil if controller.blank?

    case controller
    when "shops"
      return "app.access" if %i[show status].include?(action)
      return "settings.manage" if action == :update
    when "orders"
      return "orders.view" if %i[index show].include?(action)
      return "pdv.manage" if action == :create
      return "orders.manage" if %i[update confirm_scheduled release_scheduled].include?(action)
    when "admin_customers"
      return "customers.manage"
    when "users"
      return "users.manage"
    when "cash_registers"
      return "cash_register.manage"
    when "tables", "table_sessions"
      return "tables.manage"
    when "coupons"
      return "marketing.manage"
    when "ingredients", "catalog_categories", "catalog_groups", "catalog_items", "catalog_complement_groups", "catalog_templates"
      return "catalog.manage"
    when "shop_delivery_configs", "shop_payment_configs", "shop_schedule_configs", "shop_order_flow_configs", "shop_working_schedules", "shop_delivery_neighborhoods"
      return "settings.manage"
    when "monthly_charges", "referrals", "commissions", "commission_payouts"
      return "finance.view"
    when "shop_reseller_configs"
      # dados de recebimento (chave PIX): ler = finance.view, alterar = settings.manage
      return action == :update ? "settings.manage" : "finance.view"
    end

    return "reports.view" if controller.start_with?("reports/")

    nil
  end
end
