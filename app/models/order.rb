class Order < ApplicationRecord
  belongs_to :customer, optional: true
  belongs_to :shop
  belongs_to :group, class_name: "ShopGroup", inverse_of: :orders
  belongs_to :coupon, optional: true
  belongs_to :table_session, optional: true
  has_one :order_address, dependent: :destroy
  # Por id: editar um item (UPDATE) não pode trocá-lo de lugar na lista do pedido
  has_many :order_items, -> { order(:id) }, dependent: :destroy, inverse_of: :order
  has_many :order_payments, -> { order(:id) }, dependent: :destroy
  belongs_to :cash_register_transaction, optional: true, dependent: :destroy
  belongs_to :created_by_user, class_name: "User", optional: true
  belongs_to :delivery_person_user, class_name: "User", optional: true
  has_one :order_review, dependent: :destroy
  has_many :print_jobs, dependent: :destroy

  audited only: [ :payment_method ]

  # Quem cancelou (quando o cancelamento passa por um usuário da loja logado)
  belongs_to :cancelled_by_user, class_name: "User", optional: true

  enum :status, {
    received: 0,
    accepted: 1,
    in_analysis: 2,
    in_preparation: 3,
    ready: 4,
    left_for_delivery: 5,
    delivered: 6,
    cancelled: 7
  }

  # Do "Pronto" em diante (pronto, saiu para entrega, entregue): peso, quantidade, preço e itens não mudam mais; só o pagamento
  ITEMS_LOCKED_STATUSES = %w[ready left_for_delivery delivered].freeze

  enum :payment_method, {
    cash: 0,
    debit: 1,
    credit: 2,
    manual_pix: 3,
    asaas_pix: 4,
    store_credit: 5,
    food_voucher: 6
  }

  enum :manual_pix_payment_moment, {
    on_delivery: 0,
    on_order: 1
  }, prefix: :manual_pix_moment

  enum :cancellation_reason_type, {
    client_requested: 0,
    payment_rejected: 1,
    out_of_stock: 2,
    delivery_unavailable: 3,
    other: 4,
    address_not_found: 5,
    customer_absent: 6,
    customer_refused: 7,
    delivery_area_unsafe: 8,
    delivery_refused_no_payment: 9
  }, prefix: :cancelled_for

  OPERATIONAL_CUTOFF_HOUR = 2

  scope :from_today, lambda {
    cutoff = Time.current.change(hour: OPERATIONAL_CUTOFF_HOUR)
    cutoff -= 1.day if Time.current.hour < OPERATIONAL_CUTOFF_HOUR
    where("orders.created_at >= ?", cutoff)
  }
  scope :recently_updated, lambda {
    cutoff = Time.current.change(hour: OPERATIONAL_CUTOFF_HOUR)
    cutoff -= 1.day if Time.current.hour < OPERATIONAL_CUTOFF_HOUR
    where("orders.updated_at >= ?", cutoff)
  }
  # Agendados: aguardando o horário (recebido, com data marcada e ainda não liberado)
  scope :scheduled_pending, -> { where(status: :received, scheduled_released_at: nil).where.not(scheduled_for: nil) }
  scope :scheduled_due, ->(now = Time.current) { scheduled_pending.where("orders.scheduled_for <= ?", now) }
  scope :in_progress, -> { where.not(status: [ :delivered, :cancelled ]) }
  scope :operational, -> { from_today.or(in_progress).or(recently_updated) }
  scope :with_broadcast_includes, -> {
    includes(
      { order_address: :shop_delivery_neighborhood }, :customer, :coupon, :shop, :order_payments,
      table_session: :table,
      order_items: [ { catalog_item: :free_delivery_neighborhoods }, :order_item_extras, :order_item_prepare_methods, { order_item_steps: :catalog_item_step }, :order_item_complements ]
    )
  }

  # Venda entregue sem aviso de "pago" (PDV balcão) não marca pago sozinha; entrega direta do PDV pula o fluxo de status
  attr_accessor :skip_status_flow

  # Valor do pedido sem o acréscimo/desconto da forma de pagamento (base para dividir o pagamento)
  def report_at
    return paid_at unless delivered?

    [ paid_at, delivered_at || updated_at ].compact.min
  end

  def base_total
    [ total_items_price.to_d + delivery_fee.to_d - discount_amount.to_d + pickup_adjustment_amount.to_d + manual_adjustment.to_d, 0 ].max
  end

  # Faturamento: pedido ENTREGUE conta como pago (sem mudar o status do pagamento: o motoboy recebe e o caixa só dá a baixa
  # depois), então não depende de paid_at. Pedido não entregue só conta quando já está pago. Cancelado nunca conta
  # (cada relatório já exclui). Data = a mais antiga entre pagamento e entrega: dar/desfazer a baixa depois não muda o dia/mês.
  REPORT_AT_SQL = "(CASE WHEN orders.status = 6 THEN LEAST(orders.paid_at, COALESCE(orders.delivered_at, orders.updated_at)) ELSE orders.paid_at END)".freeze
  scope :reported_between, ->(from, to) { where("#{REPORT_AT_SQL} >= ? AND #{REPORT_AT_SQL} <= ?", from, to) }

  # Pagamento trocado/dividido depois de pago: o caixa acompanha (cada forma com o seu valor)
  def resync_cash_register_payment!
    return unless paid_at.present? && !cancelled? && shop.current_cash_register

    if order_payments.any?
      register_split_payments
    elsif (kind = SPLIT_CASH_KINDS[payment_method])
      create_or_update_cash_register_transaction(kind)
    end
  end

  DELIVERY_OBSERVATION_LABEL = "OBS. DA ENTREGA:".freeze

  # Retirada não mostra a observação da entrega; o texto fica guardado para o caso de o pedido voltar a ser entrega
  def visible_delivery_observation
    delivery_observation unless withdrawal?
  end

  # Pedido e entrega em um texto só, para conector e app antigos, que só conhecem `observation`
  def combined_observation
    delivery = visible_delivery_observation
    [ observation, delivery && "#{DELIVERY_OBSERVATION_LABEL} #{delivery}" ].compact_blank.join("\n").presence
  end

  # Cliente antigo pode gravar de volta o texto que leu: tira a parte da entrega para não duplicar
  def without_delivery_observation(text)
    return text.presence if delivery_observation.blank?

    text.to_s.delete_suffix("#{DELIVERY_OBSERVATION_LABEL} #{delivery_observation}").rstrip.presence
  end

  def scheduled?
    scheduled_for.present?
  end

  # Aguardando o horário combinado (ainda fora do fluxo normal do painel)
  def scheduled_pending?
    scheduled? && received? && scheduled_released_at.nil?
  end

  def cash_payment_amount
    if order_payments.loaded? ? order_payments.any? : order_payments.exists?
      cash_part = order_payments.find { |payment| payment.payment_method == "cash" }
      cash_part&.amount&.to_d
    elsif cash?
      total_price.to_d
    end
  end

  def cash_payment?
    cash_payment_amount.present?
  end

  def change_amount
    cash_due = cash_payment_amount
    return nil unless cash_due && change_for.present?

    [ change_for.to_d - cash_due, 0.to_d ].max
  end

  before_validation :sync_group_from_shop
  validates :change_for, numericality: { greater_than: 0 }, allow_nil: true
  validate :group_not_delinquent, on: :create
  validate :pickup_cannot_leave_for_delivery
  validate :valid_status_transition, if: :status_changed?

  before_update :record_status_timestamps
  # O painel mostra o nome do entregador; quem atribui só pelo id (app do entregador, integrações) não deixa o nome em branco
  before_save { self.delivery_person = delivery_person_user.name if delivery_person_user_id_changed? && delivery_person_user && delivery_person.blank? }
  # after_commit: uma edição (itens, totais, status) salva o pedido várias vezes na mesma transação e
  # deve avisar uma vez só, já com tudo gravado.
  # Criar o pedido é uma transação só (Orders::Organizers::Create): um aviso só, na criação.
  after_commit :broadcast_update, on: [ :create, :update ]
  after_update :handle_cash_register_transaction
  after_update :enqueue_automatic_print_jobs, if: :saved_change_to_status?

  private

  def sync_group_from_shop
    self.group_id ||= shop&.group_id
  end

  def group_not_delinquent
    if shop&.billing_delinquent? || group&.billing_delinquent?
      errors.add(:base, "Loja com pagamento pendente. Não é possível criar novos pedidos.")
    end
  end

  def pickup_cannot_leave_for_delivery
    if withdrawal? && status_changed? && status == "left_for_delivery"
      errors.add(:status, "pedidos de retirada não podem ter status 'saiu para entrega'")
    end
  end

  def valid_status_transition
    return if cancelled? || skip_status_flow

    flow_config = shop&.shop_order_flow_config
    return unless flow_config

    # Pedidos de retirada pulam left_for_delivery (ver ShopOrderFlowConfig#path_for)
    return if withdrawal? && status == "delivered" && status_was == "ready"

    unless flow_config.valid_transition?(status_was, status, withdrawal: withdrawal?)
      errors.add(:status, "transição inválida de '#{status_was}' para '#{status}'")
    end
  end

  def handle_cash_register_transaction
    return unless shop.current_cash_register

    if saved_change_to_paid_at? && paid_at.present? && status != "cancelled"
      return register_split_payments if order_payments.any?

      case payment_method
      when "cash"
        create_or_update_cash_register_transaction(:order_cash)
      when "debit"
        create_or_update_cash_register_transaction(:order_debit)
      when "credit"
        create_or_update_cash_register_transaction(:order_credit)
      when "manual_pix", "asaas_pix"
        create_or_update_cash_register_transaction(:order_pix)
      when "store_credit"
        create_or_update_cash_register_transaction(:order_store_credit)
      when "food_voucher"
        create_or_update_cash_register_transaction(:order_food_voucher)
      end
    end

    undo_cash_register_payment if saved_change_to_paid_at? && paid_at.nil? && status != "cancelled"
    reverse_cash_register_payment if saved_change_to_status? && status == "cancelled"
  end

  # Baixa desfeita (operador marcou pago por engano): o recebimento sai do caixa. No caixa aberto a entrada some;
  # se estava em um caixa já fechado, entra um estorno no caixa atual. O vínculo é limpo para a próxima baixa gerar outra entrada.
  def undo_cash_register_payment
    register = shop.current_cash_register
    holders = order_payments.any? ? order_payments.to_a : [ self ]
    holders.each do |holder|
      transaction = holder.cash_register_transaction
      next if transaction.nil?

      holder.update_column(:cash_register_transaction_id, nil)
      if transaction.cash_register_id == register.id
        transaction.destroy
      else
        register.cash_register_transactions.create!(kind: :order_canceled, amount: transaction.amount, description: "Baixa desfeita do pedido ##{id}")
      end
    end
  end

  SPLIT_CASH_KINDS = {
    "cash" => :order_cash, "debit" => :order_debit, "credit" => :order_credit, "manual_pix" => :order_pix,
    "asaas_pix" => :order_pix, "store_credit" => :order_store_credit, "food_voucher" => :order_food_voucher
  }.freeze

  # Pedido dividido: uma entrada no caixa por forma de pagamento, cada uma com o seu valor
  def register_split_payments
    order_payments.each do |payment|
      kind = SPLIT_CASH_KINDS[payment.payment_method]
      next if kind.nil?

      transaction = shop.current_cash_register.cash_register_transactions.find_or_initialize_by(id: payment.cash_register_transaction_id)
      transaction.update!(kind: kind, amount: payment.amount, description: "Pagamento do pedido ##{id} (#{payment.payment_method})")
      payment.update_column(:cash_register_transaction_id, transaction.id)
    end
  end

  # Estorno: o pagamento continua como entrada e o cancelamento entra como saída de mesmo valor (saldo zero).
  # Pedido que nunca foi pago não movimenta o caixa.
  def reverse_cash_register_payment
    return reverse_split_payments if order_payments.any?

    payment = cash_register_transaction
    return if payment.nil? || payment.order_canceled?

    shop.current_cash_register.cash_register_transactions.create!(
      kind: :order_canceled, amount: payment.amount, description: "Cancelamento do pedido ##{id}"
    )
  end

  def reverse_split_payments
    order_payments.includes(:cash_register_transaction).each do |part|
      next if part.cash_register_transaction.nil? || part.cash_register_transaction.order_canceled?

      shop.current_cash_register.cash_register_transactions.create!(
        kind: :order_canceled, amount: part.amount, description: "Cancelamento do pedido ##{id}"
      )
    end
  end

  def enqueue_automatic_print_jobs
    OrderPrintJobs::EnqueueAutomatic.call(self, trigger: status)
  rescue StandardError => error
    Rails.logger.error("Falha ao enfileirar impressão do pedido #{id}: #{error.message}")
  end

  def create_or_update_cash_register_transaction(kind)
    description = "Pagamento do pedido ##{id}"

    if cash_register_transaction.present?
      cash_register_transaction.update!(kind: kind, amount: total_price, description: description)
    else
      transaction = shop.current_cash_register.cash_register_transactions.create!(
        kind: kind, amount: total_price, description: description
      )
      update_column(:cash_register_transaction_id, transaction.id)
    end
  end

  # Usuário que está agindo agora: o do Audited (requisição HTTP ou Audited.audit_class.as_user no canal)
  def acting_user_id
    user = Audited.store[:audited_user] || Audited.store[:current_controller]&.try(:current_user)
    user.id if user.is_a?(User)
  end

  def record_status_timestamps
    if status_changed? && status == "cancelled" && cancelled_at.nil?
      self.cancelled_at = Time.current
      self.cancelled_by_user_id ||= acting_user_id
    end

    if status_changed? && status == "accepted" && accepted_at.nil?
      self.accepted_at = Time.current
    end

    if status_changed? && status == "ready" && ready_at.nil?
      self.ready_at = Time.current
    end

    if status_changed? && status == "left_for_delivery" && left_for_delivery_at.nil?
      self.left_for_delivery_at = Time.current
    end

    if status_changed? && status == "delivered" && delivered_at.nil?
      self.delivered_at = Time.current
    end

    if status_changed? && status == "delivered" && review_token.nil?
      self.review_token = SecureRandom.urlsafe_base64(32)
    end
  end

  def broadcast_update
    ActionCable.server.broadcast("order_#{id}", {
      event: "order_updated",
      data: OrderSerializer.new(self)
    })

    # Painel do lojista: só o pedido que mudou (o resto da lista já está na tela). Mandar a lista inteira a
    # cada alteração fazia o payload e o tempo de cada salvamento crescerem com o número de pedidos do dia.
    ActionCable.server.broadcast("order_admin_v2_#{shop_id}", {
      event: "order_upserted",
      data: OrderSerializer.board(Order.with_broadcast_includes.where(id: id))
    })
    # Clientes antigos continuam recebendo a lista inteira, mas fora desta requisição (ver o job)
    Orders::BroadcastLegacyAdminJob.enqueue_debounced(shop_id)

    # Histórico inteiro do cliente: fora da requisição e agrupado (ver o job)
    Orders::BroadcastCustomerOrdersJob.enqueue_debounced(customer_id) if customer_id.present?
  end
end
