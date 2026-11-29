module PermissionAuthorizable
  extend ActiveSupport::Concern

  # Quem lança pedido (PDV) ou edita itens precisa LER o que a tela usa: formas de pagamento, entrega,
  # cardápio, mesas e horários. Só leitura: alterar continua exigindo a permissão de cadastro/configuração.
  READ_FOR_ORDER_STAFF = %w[pdv.manage orders.manage].freeze
  READ_ONLY_ACTIONS = %i[index show].freeze

  private

  # Libera a leitura (index/show) para quem opera pedidos, além de quem gerencia o cadastro
  def with_order_staff_read(permission, action)
    READ_ONLY_ACTIONS.include?(action) ? [ permission, *READ_FOR_ORDER_STAFF ] : permission
  end

  def authorize_permission!
    permission = required_permission_for_request
    return if permission.blank?
    return if current_user.nil?
    return if current_user.owner?
    return if Array(permission).any? { |key| current_user.can?(key) }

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
