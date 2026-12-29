module Orders
  module Interactors
    # Pedido sem itens nunca é criado (a API aceitava `items: []` e gerava pedido de R$ 0,00).
    # Item vendido por peso exige o peso: sem ele o preço era calculado como 1 kg.
    class ValidateItems
      include Interactor

      def call
        items = context.params[:items]
        context.fail!(error: "Adicione pelo menos um item ao pedido") unless items.is_a?(Array) && items.any?

        ids = items.filter_map { |item| item[:catalog_item_id] }
        weighed = CatalogItem.where(id: ids).select { |catalog_item| catalog_item.weight_per_kg? || catalog_item.weight_per_g? }.index_by { |catalog_item| catalog_item.id.to_s }
        items.each do |item|
          catalog_item = weighed[item[:catalog_item_id].to_s]
          next unless catalog_item

          weight = item[:weight].to_d
          context.fail!(error: "Informe o peso de #{catalog_item.name}") unless weight.positive?
          # A equipe lança o peso lido na balança; o cliente respeita os limites que a tela usa
          validate_limits(catalog_item, weight) if context.created_by_user_id.blank?
        end
      end

      private

      def validate_limits(catalog_item, weight)
        unit = catalog_item.weight_per_g? ? "g" : "kg"
        min = catalog_item.min_weight.presence || (unit == "g" ? 100 : 0.1)
        max = catalog_item.max_weight
        context.fail!(error: "Peso mínimo de #{catalog_item.name}: #{format_weight(min)} #{unit}") if weight < min.to_d
        context.fail!(error: "Peso máximo de #{catalog_item.name}: #{format_weight(max)} #{unit}") if max&.positive? && weight > max.to_d
      end

      def format_weight(value)
        value.to_d.to_s("F").delete_suffix(".0").tr(".", ",")
      end
    end
  end
end
