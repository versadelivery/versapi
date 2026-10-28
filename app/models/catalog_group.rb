class CatalogGroup < ApplicationRecord
  belongs_to :shop
  belongs_to :catalog_category, optional: true

  # Grupos de uma categoria desativada não aparecem na vitrine (nem quando nenhuma categoria está ativa)
  scope :in_active_category, -> { left_joins(:catalog_category).where("catalog_categories.id IS NULL OR catalog_categories.active = TRUE") }
  has_many :catalog_items, dependent: :destroy

  scope :active_only, -> { where(active: true) }

  validates :name, presence: true, uniqueness: { scope: :shop_id }
  validates :priority, numericality: { only_integer: true, greater_than_or_equal_to: 0 }, allow_nil: true

  # Renumera 1..n na ordem de ids recebida, numa unica query
  def self.renumber!(ids)
    return if ids.empty?

    cases = ids.each_index.map { "WHEN ? THEN ?" }.join(" ")
    binds = ids.each_with_index.flat_map { |id, index| [ id, index + 1 ] }
    where(id: ids).update_all([ "priority = CASE id #{cases} END", *binds ])
  end

  # Move o grupo para a posicao (1 = primeiro) e renumera os demais sem empates
  def move_to!(position)
    others = shop.catalog_groups.where.not(id: id).order(priority: :asc, created_at: :asc, id: :asc).pluck(:id)
    index = position.to_i.clamp(1, others.size + 1) - 1
    self.class.renumber!(others.insert(index, id))
    reload
  end

  # Fecha o buraco deixado por uma exclusao
  def self.compact!(shop)
    renumber!(shop.catalog_groups.order(priority: :asc, created_at: :asc, id: :asc).pluck(:id))
  end
end
