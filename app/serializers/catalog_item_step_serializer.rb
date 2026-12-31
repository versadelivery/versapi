class CatalogItemStepSerializer < ApplicationSerializer
  attributes :name, :description, :required, :print_label, :include_in_print

  attribute :options do |object, params|
    # Opção inativa (sem estoque) só aparece para o admin; vitrine/PDV não oferecem
    options = params&.dig(:admin) ? object.catalog_item_step_options : object.catalog_item_step_options.select(&:active)
    CatalogItemStepOptionSerializer.new(options, params: params)
  end
end
