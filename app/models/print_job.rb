class PrintJob < ApplicationRecord
  MODES = %w[summary complete].freeze
  FONT_SIZES = %w[small medium large].freeze
  SOURCES = %w[manual automatic].freeze
  STATUSES = %w[pending processing printed failed].freeze
  # Cupom longo por BLE passa de 2 minutos: reserva curta demais imprimia duas vezes
  RESERVATION_TIMEOUT = 4.minutes
  MAX_ATTEMPTS = 5
  # Mais velho que isso não sai sozinho; só com reimpressão
  EXPIRES_AFTER = 12.hours

  belongs_to :shop
  belongs_to :order

  validates :receipt_mode, inclusion: { in: MODES }
  validates :font_size, inclusion: { in: FONT_SIZES }
  validates :source, inclusion: { in: SOURCES }
  validates :status, inclusion: { in: STATUSES }

  # Depois de falhar, espera tentativas² x 10 s para não travar a fila
  scope :available, lambda {
    where(
      "(print_jobs.status = 'processing' AND print_jobs.claimed_at < :stale) OR " \
      "(print_jobs.status IN ('pending', 'failed') AND (print_jobs.attempts = 0 OR print_jobs.claimed_at IS NULL OR " \
      "print_jobs.claimed_at + (print_jobs.attempts * print_jobs.attempts * INTERVAL '10 seconds') < :now))",
      stale: RESERVATION_TIMEOUT.ago, now: Time.current
    ).where("print_jobs.attempts < ?", MAX_ATTEMPTS).where("print_jobs.created_at > ?", EXPIRES_AFTER.ago)
  }

  scope :in_progress, lambda {
    where(status: "processing").where("print_jobs.claimed_at > ?", RESERVATION_TIMEOUT.ago)
  }

  # Não saiu no papel e precisa de alguém: falhou, esgotou as tentativas ou está parado há mais de 10 minutos
  scope :unprinted, lambda {
    joins(:order)
      .where("print_jobs.created_at > ?", 24.hours.ago)
      .where.not(orders: { status: "cancelled" })
      .where.not(status: "printed")
      .where.not("print_jobs.status = 'processing' AND print_jobs.claimed_at > ?", RESERVATION_TIMEOUT.ago)
      .where(
        "NOT EXISTS (SELECT 1 FROM print_jobs newer WHERE newer.order_id = print_jobs.order_id " \
        "AND newer.receipt_mode = print_jobs.receipt_mode AND newer.id > print_jobs.id)"
      )
      .where(
        "print_jobs.status = 'failed' OR print_jobs.attempts >= ? OR print_jobs.created_at < ?",
        MAX_ATTEMPTS, 10.minutes.ago
      )
  }

  def in_progress?
    status == "processing" && claimed_at.present? && claimed_at > RESERVATION_TIMEOUT.ago
  end

  # Ainda pode sair sozinho
  def deliverable?
    attempts < MAX_ATTEMPTS && created_at > EXPIRES_AFTER.ago
  end
end
