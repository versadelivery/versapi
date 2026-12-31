module OrderItems
  # Uma regra só de quantidade e peso, usada na criação e na edição do pedido. Devolve a mensagem de erro, ou nil.
  module QuantityCheck
    MAX_WEIGHT = BigDecimal("9999999.999") # maior peso que a coluna decimal(10,3) guarda
    OUT_OF_RANGE = "O valor do pedido passou do limite. Confira as quantidades.".freeze
    NUMBER = /\A\s*[+-]?\d+(\.\d+)?\s*\z/

    def self.call(quantity:, weight:, name:, weighed:)
      return "O peso de #{name} passou do limite" if weight.present? && weight.to_s.to_d > MAX_WEIGHT
      # Item por peso sem quantidade vale uma unidade
      return if weighed && quantity.blank?

      number = to_number(quantity)
      return "Informe a quantidade de #{name}" unless number&.positive?
      return "Quantidade máxima de #{name}: #{OrderItem::MAX_QUANTITY}" if number > OrderItem::MAX_QUANTITY

      "A quantidade de #{name} deve ser um número inteiro" unless (number % 1).zero?
    end

    # Itens do cardápio da loja, por id em texto. Item de outra loja ou apagado fica para quem já dá essa mensagem.
    def self.catalog_items(items, shop_id)
      CatalogItem.joins(:catalog_group)
                 .where(catalog_groups: { shop_id: shop_id }, id: items.filter_map { |item| item[:catalog_item_id] })
                 .index_by { |catalog_item| catalog_item.id.to_s }
    end

    # Texto só vale se for um número escrito por inteiro: "1e3" viraria 1 ao gravar
    def self.to_number(value)
      return value if value.is_a?(Numeric)

      BigDecimal(value.strip) if value.is_a?(String) && value.match?(NUMBER)
    end
    private_class_method :to_number
  end
end
