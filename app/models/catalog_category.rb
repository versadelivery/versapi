class CatalogCategory < ApplicationRecord
  DAY_KEYS = %w[sunday monday tuesday wednesday thursday friday saturday].freeze
  DAY_LABELS = %w[domingo segunda-feira terça-feira quarta-feira quinta-feira sexta-feira sábado].freeze

  belongs_to :shop
  # Imagem ilustrativa opcional; sem ela os clientes exibem um vetor padrao da categoria
  has_one_attached :image
  include ValidatesImage
  has_many :catalog_groups, -> { order(priority: :asc, created_at: :asc) }, dependent: :nullify

  scope :active_only, -> { where(active: true) }

  validates :name, presence: true, uniqueness: { scope: :shop_id }
  validates :priority, numericality: { only_integer: true, greater_than_or_equal_to: 0 }
  validate :at_least_one_weekday

  # Categoria ativa e liberada para o dia da semana de `time` (mesma regra de dias dos itens)
  def available_on?(time = Time.current)
    active? && public_send("#{DAY_KEYS[time.wday]}_active")
  end

  def available_days_label
    labels = DAY_KEYS.each_with_index.filter_map { |day, index| DAY_LABELS[index] if public_send("#{day}_active") }
    labels.to_sentence(words_connector: ", ", two_words_connector: " e ", last_word_connector: " e ")
  end

  private

  def at_least_one_weekday
    return if DAY_KEYS.any? { |day| public_send("#{day}_active") }

    errors.add(:base, "Selecione pelo menos um dia da semana")
  end
end
