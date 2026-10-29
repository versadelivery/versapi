module CatalogTemplates
  # Template-base de catalogo (config/catalog_templates/default.yml) com chaves estaveis (slug do nome)
  module Template
    PATH = Rails.root.join("config/catalog_templates/default.yml")
    WEIGHT_DEFAULTS = { min_weight: 0.1, max_weight: 5, measure_interval: 0.1 }.freeze

    def self.tree
      @tree ||= YAML.safe_load_file(PATH).fetch("categories").map { |category|
        unit = category["unit"] || "kg"
        {
          key: category["name"].parameterize, name: category["name"],
          groups: category["groups"].map { |group|
            {
              key: group["name"].parameterize, name: group["name"],
              items: group["items"].map { |item|
                item = { "name" => item } if item.is_a?(String)
                { key: item["name"].parameterize, name: item["name"], unit: item["unit"] || unit }
              }
            }
          }
        }
      }.freeze
    end
  end
end
