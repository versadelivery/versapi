class OrderItemSerializer < ApplicationSerializer
  attributes :name, :print_name, :observation, :quantity, :price, :price_with_discount, :total_price, :item_type, :weight, :weight_confirmed, :weight_total, :requested_weight, :requested_weight_total

  attribute :catalog_item do |object|
    # Nenhuma tela usa foto de opção vinda do pedido, e o histórico faria 2 consultas por foto
    CatalogItemSerializer.new(object.catalog_item, params: { step_photos: false })
  end

  attribute :selected_extras do |object|
    object.order_item_extras.map do |oie|
      {
        id: oie.catalog_item_extra_id,
        name: oie.name,
        price: oie.price
      }
    end
  end

  attribute :selected_prepare_methods do |object|
    object.order_item_prepare_methods.map do |oipm|
      {
        id: oipm.catalog_item_prepare_method_id,
        name: oipm.name
      }
    end
  end

  attribute :selected_steps do |object|
    object.order_item_steps.map do |ois|
      {
        id: ois.id,
        step_name: ois.name,
        print_label: ois.catalog_item_step&.print_label,
        include_in_print: ois.catalog_item_step ? ois.catalog_item_step.include_in_print : ois.include_in_print,
        option_name: ois.value,
        price: ois.price,
        catalog_item_step_id: ois.catalog_item_step_id,
        catalog_item_step_option_id: ois.catalog_item_step_option_id
      }
    end
  end

  # Títulos configurados pelo lojista para a comanda (vazio = padrão, "0" = não imprime)
  attribute :print_labels do |object|
    item = object.catalog_item
    { assembly: item&.assembly_print_label, prepare: item&.prepare_print_label, extras: item&.extras_print_label }
  end

  attribute :complements do |object|
    object.order_item_complements.map do |oic|
      {
        id: oic.catalog_complement_option.id,
        name: oic.catalog_complement_option.name,
        price: oic.catalog_complement_option.price
      }
    end
  end
end
