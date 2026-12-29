class OrderItemSummarySerializer < ApplicationSerializer
  # The order board only needs the item snapshot.  The regular item serializer
  # also expands the complete catalog item (images, extras, steps and stock),
  # which makes the initial Action Cable payload unnecessarily large.
  attributes :name, :print_name, :observation, :quantity, :price, :price_with_discount, :total_price, :item_type, :weight, :weight_confirmed, :weight_total, :requested_weight, :requested_weight_total

  attribute :catalog_item do |object|
    if object.catalog_item
      {
        data: {
          id: object.catalog_item.id.to_s,
          type: "catalog_item",
          attributes: {
            name: object.name || object.catalog_item.name,
            print_name: object.print_name.presence || object.catalog_item.print_name,
            # A prévia da taxa na edição do pedido depende destes quatro (mesmos nomes e tipos do CatalogItemSerializer)
            free_delivery_enabled: object.catalog_item.free_delivery_enabled,
            free_delivery_scope: object.catalog_item.free_delivery_scope,
            free_delivery_max_distance_km: object.catalog_item.free_delivery_max_distance_km&.to_f,
            free_delivery_neighborhood_ids: object.catalog_item.free_delivery_neighborhoods.map(&:id)
          }
        }
      }
    end
  end

  attribute :selected_extras do |object|
    object.order_item_extras.map { |extra| { id: extra.catalog_item_extra_id, name: extra.name, price: extra.price } }
  end

  attribute :selected_prepare_methods do |object|
    object.order_item_prepare_methods.map { |method| { id: method.catalog_item_prepare_method_id, name: method.name } }
  end

  attribute :selected_steps do |object|
    object.order_item_steps.map do |step|
      {
        id: step.id,
        step_name: step.name,
        print_label: step.catalog_item_step&.print_label,
        include_in_print: step.catalog_item_step ? step.catalog_item_step.include_in_print : step.include_in_print,
        option_name: step.value,
        catalog_item_step_id: step.catalog_item_step_id,
        catalog_item_step_option_id: step.catalog_item_step_option_id
      }
    end
  end

  attribute :print_labels do |object|
    item = object.catalog_item
    { assembly: item&.assembly_print_label, prepare: item&.prepare_print_label, extras: item&.extras_print_label }
  end

  attribute :complements do |object|
    object.order_item_complements.map do |complement|
      option = complement.catalog_complement_option
      { id: option.id, name: option.name, price: option.price }
    end
  end
end
