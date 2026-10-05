class BillingTier < ApplicationRecord
  KEYS = %w[free tier_29 tier_59 tier_99 tier_149 tier_219 tier_299].freeze
  DEFAULTS = [
    { key: "free", name: "Verde", min_revenue: 0, max_revenue: 799.99, amount: 0, color: "#16A34A", position: 0 },
    { key: "tier_29", name: "Amarelo", min_revenue: 800, max_revenue: 2999.99, amount: 39, color: "#CA8A04", position: 1 },
    { key: "tier_59", name: "Azul", min_revenue: 3000, max_revenue: 7999.99, amount: 69, color: "#2563EB", position: 2 },
    { key: "tier_99", name: "Branco", min_revenue: 8000, max_revenue: 19999.99, amount: 129, color: "#9CA3AF", position: 3 },
    { key: "tier_149", name: "Prata", min_revenue: 20000, max_revenue: 49999.99, amount: 179, color: "#6B7280", position: 4 },
    { key: "tier_219", name: "Ouro", min_revenue: 50000, max_revenue: 119999.99, amount: 229, color: "#B7791F", position: 5 },
    { key: "tier_299", name: "Black", min_revenue: 120000, max_revenue: nil, amount: 299, color: "#171717", position: 6 }
  ].freeze

  validates :key, inclusion: { in: KEYS }, uniqueness: true
  validates :name, :color, presence: true
  validates :position, numericality: { only_integer: true, greater_than_or_equal_to: 0 }, uniqueness: true
  validates :min_revenue, :amount, numericality: { greater_than_or_equal_to: 0 }
  validates :max_revenue, numericality: { greater_than: :min_revenue }, allow_nil: true

  scope :ordered, -> { order(:position) }

  class << self
    def configuration
      return DEFAULTS unless table_exists?

      records = ordered.to_a
      records.size == KEYS.size ? records.map(&:as_config) : DEFAULTS
    end

    def validate_sequence(configs)
      return "Todas as sete faixas devem ser informadas" unless configs.size == KEYS.size
      return "As faixas estão fora de ordem" unless configs.map { |tier| tier[:key] } == KEYS
      return "A primeira faixa deve começar em zero" unless configs.first[:min_revenue].to_d.zero?
      return "A última faixa não deve ter limite máximo" if configs.last[:max_revenue].present?

      configs.each_cons(2) do |current, following|
        return "Somente a última faixa pode não ter limite máximo" if current[:max_revenue].blank?
        return "As faixas devem ser contínuas, sem espaços ou sobreposição" unless current[:max_revenue].to_d + 0.01.to_d == following[:min_revenue].to_d
      end

      nil
    end
  end

  def as_config
    {
      key: key,
      name: name,
      min_revenue: min_revenue.to_d,
      max_revenue: max_revenue&.to_d,
      amount: amount.to_d,
      color: color,
      position: position
    }
  end
end
