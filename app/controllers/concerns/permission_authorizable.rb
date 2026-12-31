module PermissionAuthorizable
  extend ActiveSupport::Concern

  # Quem lança pedido (PDV) ou edita itens precisa LER o que a tela usa: formas de pagamento, entrega,
  # cardápio, mesas e horários. Só leitura: alterar continua exigindo a permissão de cadastro/configuração.
  READ_FOR_ORDER_STAFF = %w[pdv.manage orders.manage].freeze
  READ_ONLY_ACTIONS = %i[index show].freeze

  MASTER_ONLY_CONTROLLERS = %w[
    monthly_charges
    shop_billing_configs
    referrals
    commissions
    commission_payouts
    shop_reseller_configs
  ].freeze

  private

  # Libera a leitura (index/show) para quem opera pedidos, além de quem gerencia o cadastro
  def with_order_staff_read(permission, action)
    READ_ONLY_ACTIONS.include?(action) ? [ permission, *READ_FOR_ORDER_STAFF ] : permission
  end

  def authorize_permission!
    return if current_user.nil?

    if master_only_request?
      return if current_user.master?

      return render_permission_denied
    end

    permission = required_permission_for_request
    return if permission.blank?
    return if current_user.master?
    return if Array(permission).any? { |key| current_user.can?(key, shop: current_shop) }

    render_permission_denied
  end

  def render_permission_denied
    render json: {
      error: "Acesso negado",
      code: "PERMISSION_DENIED"
    }, status: :forbidden
  end

  def master_only_request?
    controller = controller_path
    action = action_name.to_sym

    return true if MASTER_ONLY_CONTROLLERS.include?(controller)
    return true if controller == "groups"
    return true if controller == "group_shops" && action != :index

    false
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
      return "orders.manage" if %i[update edit confirm_scheduled release_scheduled].include?(action)
    when "print_jobs"
      # impressão lê o pedido inteiro (cliente, endereço): só quem vê pedidos
      return "orders.view"
    when "admin_customers"
      return "customers.manage"
    when "users"
      return "users.manage"
    when "cash_registers"
      return "cash_register.manage"
    when "tables", "table_sessions"
      return with_order_staff_read("tables.manage", action)
    when "coupons"
      return "marketing.manage"
    when "catalog_categories", "catalog_groups", "catalog_items", "catalog_complement_groups"
      return with_order_staff_read("catalog.manage", action)
    when "ingredients", "catalog_templates"
      return "catalog.manage"
    when "shop_delivery_configs", "shop_payment_configs", "shop_schedule_configs", "shop_working_schedules", "shop_delivery_neighborhoods"
      return with_order_staff_read("settings.manage", action)
    when "shop_order_flow_configs"
      return "settings.manage"
    when "shop_printer_configs"
      return action == :update ? "settings.manage" : [ "settings.manage", "orders.view", *READ_FOR_ORDER_STAFF ]
    end

    return "reports.view" if controller.start_with?("reports/")

    nil
  end
end
