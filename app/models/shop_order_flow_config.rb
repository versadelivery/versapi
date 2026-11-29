class ShopOrderFlowConfig < ApplicationRecord
  belongs_to :shop

  AVAILABLE_STATUSES = %w[received accepted in_analysis in_preparation ready left_for_delivery delivered].freeze
  REQUIRED_FIRST = "received"
  REQUIRED_LAST = "delivered"

  validate :statuses_are_valid
  validate :minimum_statuses
  validate :required_boundaries
  validate :statuses_in_valid_order

  def next_status(current_status)
    idx = statuses.index(current_status)
    return nil unless idx
    statuses[idx + 1]
  end

  # Retirada/balcão não passa por "saiu para entrega": o caminho dela é o fluxo da loja sem esse status
  # (assim ela não trava quando a loja não usa "pronto" e vai direto de preparo para saiu/entregue)
  def path_for(withdrawal)
    withdrawal ? statuses - [ "left_for_delivery" ] : statuses
  end

  def valid_transition?(from, to, withdrawal: false)
    return true if to == "cancelled"

    path = path_for(withdrawal)
    idx_from = path.index(from)
    idx_to = path.index(to)
    return false unless idx_from && idx_to

    idx_to == idx_from + 1
  end

  private

  def statuses_are_valid
    return unless statuses.present?

    invalid = statuses - AVAILABLE_STATUSES
    if invalid.any?
      errors.add(:statuses, "contém status inválidos: #{invalid.join(', ')}")
    end

    if statuses.uniq.length != statuses.length
      errors.add(:statuses, "contém status duplicados")
    end
  end

  def minimum_statuses
    if statuses.blank? || statuses.length < 3
      errors.add(:statuses, "deve ter pelo menos 3 status (received, um intermediário e delivered)")
    end
  end

  def required_boundaries
    return unless statuses.present?

    if statuses.first != REQUIRED_FIRST
      errors.add(:statuses, "deve começar com '#{REQUIRED_FIRST}'")
    end

    if statuses.last != REQUIRED_LAST
      errors.add(:statuses, "deve terminar com '#{REQUIRED_LAST}'")
    end
  end

  def statuses_in_valid_order
    return unless statuses.present?
    return unless (statuses - AVAILABLE_STATUSES).empty?

    statuses.each_cons(2) do |a, b|
      if AVAILABLE_STATUSES.index(a) >= AVAILABLE_STATUSES.index(b)
        errors.add(:statuses, "ordem inválida: '#{a}' não pode vir antes de '#{b}'")
        break
      end
    end
  end
end
