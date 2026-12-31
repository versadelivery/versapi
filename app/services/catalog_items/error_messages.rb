module CatalogItems
  # Converte erros de ActiveRecord em mensagens em português que o lojista consegue entender,
  # no formato { message:, fields: } (fields = { "campo" => [mensagens] } para marcar o campo no formulário).
  module ErrorMessages
    RELOAD_MESSAGE = "Algum adicional, modo de preparo, etapa, ingrediente ou complemento deste item " \
                     "não existe mais (foi alterado em outro lugar). Recarregue a página e tente novamente.".freeze

    IN_USE_MESSAGE = "Não foi possível salvar o item porque algum dado dele está em uso por outro registro.".freeze

    LABELS = {
      "name" => "Nome", "description" => "Descrição", "price" => "Preço", "image" => "Foto",
      "price_with_discount" => "Preço com desconto", "promotion_tag" => "Tag Promoção",
      "item_type" => "Tipo do item", "catalog_group" => "Grupo", "catalog_group_id" => "Grupo",
      "min_weight" => "Peso mínimo", "max_weight" => "Peso máximo", "measure_interval" => "Intervalo",
      "prepare_methods_limit" => "Limite de modos de preparo", "assembly_pricing_mode" => "Preço da montagem",
      "cost" => "Custo", "ncm_code" => "NCM", "priority" => "Prioridade",
      "barcode" => "Código de barras", "scale_code" => "Código na balança",
      "free_delivery_enabled" => "Frete grátis",
      "free_delivery_scope" => "Abrangência do frete grátis",
      "free_delivery_max_distance_km" => "Distância máxima de frete grátis (km)",
      "free_delivery_neighborhood_ids" => "Bairros com frete grátis"
    }.freeze

    NESTED_LABELS = {
      "catalog_item_extras" => "Adicional",
      "catalog_item_prepare_methods" => "Modo de preparo",
      "catalog_item_steps" => "Etapa",
      "catalog_item_steps.catalog_item_step_options" => "Opção da etapa"
    }.freeze

    TYPES = {
      blank: "não pode ficar em branco",
      required: "é obrigatório",
      invalid: "é inválido",
      not_a_number: "deve ser um número",
      not_an_integer: "deve ser um número inteiro",
      inclusion: "tem um valor inválido",
      greater_than: "deve ser maior que %{count}",
      greater_than_or_equal_to: "deve ser maior ou igual a %{count}",
      too_long: "é muito longo (máximo %{count} caracteres)"
    }.freeze

    module_function

    def from_record(record)
      messages = []
      fields = Hash.new { |h, k| h[k] = [] }

      record.errors.each do |error|
        text = translate(error)
        fields[error.attribute.to_s] << text
        # Erro do registro inteiro (:base) já é uma frase completa
        messages << (error.attribute == :base ? text : "#{label(error.attribute.to_s)}: #{text}")
      end

      { message: messages.uniq.join("; "), fields: fields.to_h }
    end

    def translate(error)
      if error.attribute == :name && error.type == :taken
        return error.base.is_a?(CatalogCategory) ? "já existe uma categoria com esse nome" : "já existe um item com esse nome neste grupo"
      end

      template = TYPES[error.type]
      return error.message unless template.is_a?(String)

      format(template, count: error.options[:count])
    end

    def label(attribute)
      return LABELS.fetch(attribute, attribute.humanize) unless attribute.include?(".")

      *path, field = attribute.split(".")
      nested = NESTED_LABELS[path.join(".")] || NESTED_LABELS[path.last] || path.last.humanize
      field_label = { "name" => "Nome", "price" => "Preço", "image" => "Foto" }.fetch(field, field.humanize)
      "#{nested} (#{field_label})"
    end
  end
end
