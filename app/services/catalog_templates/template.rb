module CatalogTemplates
  # Template-base de catalogo (config/catalog_templates/default.yml) com chaves estaveis (slug do nome)
  module Template
    PATH = Rails.root.join("config/catalog_templates/default.yml")
    WEIGHT_DEFAULTS = { "kg" => [ 0.1, 5, 0.1 ], "g" => [ 5, 1000, 10 ] }.freeze

    # unit e weights: item > grupo > categoria; item "un" nao tem peso
    def self.tree
      @tree ||= YAML.safe_load_file(PATH).fetch("categories").map { |category|
        {
          key: category["name"].parameterize, name: category["name"],
          groups: category["groups"].map { |group|
            {
              key: group["name"].parameterize, name: group["name"],
              items: group["items"].map { |item|
                item = { "name" => item } if item.is_a?(String)
                unit = item["unit"] || group["unit"] || category["unit"] || "kg"
                weights = unit == "un" ? nil : (item["weights"] || group["weights"] || category["weights"] || WEIGHT_DEFAULTS.fetch(unit))
                { key: item["name"].parameterize, name: item["name"], unit: unit,
                  weights: weights && %i[min_weight max_weight measure_interval].zip(weights).to_h }
              }
            }
          }
        }
      }.freeze
    end
  end
end
