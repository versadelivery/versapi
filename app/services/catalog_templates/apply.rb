module CatalogTemplates
  # Copia para a loja so o que foi marcado. Idempotente: categoria/grupo/item que ja existe (mesmo nome) e reaproveitado.
  # Itens nascem inativos e sem preco; o lojista define depois no Ajuste R$.
  class Apply
    ITEM_TYPES = { "kg" => :weight_per_kg, "g" => :weight_per_g, "un" => :unit }.freeze

    def self.call(shop:, selection:)
      new(shop, selection).call
    end

    def initialize(shop, selection)
      @shop = shop
      @selection = selection
      @created = { categories: 0, groups: 0, items: 0 }
    end

    def call
      ActiveRecord::Base.transaction do
        Template.tree.each do |category|
          picked = @selection[category[:key]]
          next unless picked.is_a?(Hash)

          groups = category[:groups].filter_map { |group| [ group, Array(picked[group[:key]]) ] if picked[group[:key]].present? }
          next if groups.empty?

          record = ensure_category(category)
          groups.each { |group, keys| apply_group(record, group, keys) }
        end
      end
      @created
    end

    private

    def ensure_category(category)
      @shop.catalog_categories.find_or_create_by!(name: category[:name]) { |record| @created[:categories] += 1 }
    end

    def apply_group(category, group, keys)
      record = @shop.catalog_groups.find_or_create_by!(name: group[:name]) do |new_group|
        new_group.catalog_category = category
        new_group.priority = @shop.catalog_groups.count + 1
        @created[:groups] += 1
      end
      priority = record.catalog_items.maximum(:priority).to_i
      group[:items].each do |item|
        next unless keys.include?(item[:key])

        record.catalog_items.find_or_create_by!(name: item[:name]) do |new_item|
          new_item.assign_attributes(item_type: ITEM_TYPES.fetch(item[:unit]), active: false, price: nil, priority: priority += 1)
          new_item.assign_attributes(item[:weights]) if item[:weights]
          @created[:items] += 1
        end
      end
    end
  end
end
