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
          next unless catalog_item && !item[:weight].to_d.positive?

          context.fail!(error: "Informe o peso de #{catalog_item.name}")
        end
      end
    end
  end
end
