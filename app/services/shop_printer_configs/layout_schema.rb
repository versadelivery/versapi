module ShopPrinterConfigs
  module LayoutSchema
    VIAS = %w[complete summary whatsapp].freeze
    FONT_SIZES = %w[small medium].freeze
    ITEM_BLOCKS = %w[items_title item_quantity_unit item_name item_unit_price item_total_price item_steps item_prepare item_extras].freeze
    NO_CENTER_BLOCKS = %w[item_quantity_unit item_name item_unit_price item_total_price].freeze

    BLOCK_ORDER = %w[
      shop_name
      shop_address
      shop_cnpj
      order_number
      order_type
      datetime
      customer_name
      customer_phone
      customer_address
      delivery_person
      items_title
      item_quantity_unit
      item_name
      item_unit_price
      item_total_price
      item_steps
      item_prepare
      item_extras
      order_observation
      delivery_observation
      financial_summary
      order_total
      payment
      footer
    ].freeze

    def self.block(enabled:, bold: false, inverted: false, centered: false, font_size: "medium")
      {
        "enabled" => enabled,
        "bold" => bold,
        "inverted" => inverted,
        "centered" => centered,
        "font_size" => font_size
      }.freeze
    end

    DEFAULTS = {
      "complete" => {
        "shop_name" => block(enabled: true, bold: true, centered: true, font_size: "medium"),
        "shop_address" => block(enabled: true, centered: true, font_size: "small"),
        "shop_cnpj" => block(enabled: true, centered: true, font_size: "medium"),
        "order_number" => block(enabled: true, bold: true, centered: true, font_size: "medium"),
        "order_type" => block(enabled: true, bold: true, centered: true, font_size: "medium"),
        "datetime" => block(enabled: true, font_size: "medium"),
        "customer_name" => block(enabled: true, font_size: "medium"),
        "customer_phone" => block(enabled: true, font_size: "medium"),
        "customer_address" => block(enabled: true, font_size: "small"),
        "delivery_person" => block(enabled: true, font_size: "medium"),
        "items_title" => block(enabled: false, font_size: "medium"),
        "item_quantity_unit" => block(enabled: true, font_size: "medium"),
        "item_name" => block(enabled: true, font_size: "medium"),
        "item_unit_price" => block(enabled: true, font_size: "medium"),
        "item_total_price" => block(enabled: true, font_size: "medium"),
        "item_steps" => block(enabled: true, font_size: "medium"),
        "item_prepare" => block(enabled: true, font_size: "medium"),
        "item_extras" => block(enabled: true, font_size: "medium"),
        "order_observation" => block(enabled: true, font_size: "small"),
        "delivery_observation" => block(enabled: true, font_size: "small"),
        "financial_summary" => block(enabled: true, font_size: "medium"),
        "order_total" => block(enabled: true, bold: true, font_size: "medium"),
        "payment" => block(enabled: true, font_size: "medium"),
        "footer" => block(enabled: true, centered: true, font_size: "medium")
      }.freeze,
      "summary" => {
        "shop_name" => block(enabled: false, bold: true, centered: true, font_size: "medium"),
        "shop_address" => block(enabled: false, centered: true, font_size: "small"),
        "shop_cnpj" => block(enabled: false, centered: true, font_size: "medium"),
        "order_number" => block(enabled: true, bold: true, centered: true, font_size: "medium"),
        "order_type" => block(enabled: true, bold: true, centered: true, font_size: "medium"),
        "datetime" => block(enabled: true, font_size: "medium"),
        "customer_name" => block(enabled: true, font_size: "medium"),
        "customer_phone" => block(enabled: false, font_size: "medium"),
        "customer_address" => block(enabled: false, font_size: "small"),
        "delivery_person" => block(enabled: false, font_size: "medium"),
        "items_title" => block(enabled: false, font_size: "medium"),
        "item_quantity_unit" => block(enabled: true, font_size: "medium"),
        "item_name" => block(enabled: true, font_size: "medium"),
        "item_unit_price" => block(enabled: false, font_size: "medium"),
        "item_total_price" => block(enabled: false, font_size: "medium"),
        "item_steps" => block(enabled: true, font_size: "medium"),
        "item_prepare" => block(enabled: true, bold: true, inverted: true, font_size: "medium"),
        "item_extras" => block(enabled: true, font_size: "medium"),
        "order_observation" => block(enabled: true, bold: true, font_size: "medium"),
        "delivery_observation" => block(enabled: true, bold: true, font_size: "medium"),
        "financial_summary" => block(enabled: false, font_size: "medium"),
        "order_total" => block(enabled: false, bold: true, font_size: "medium"),
        "payment" => block(enabled: false, font_size: "medium"),
        "footer" => block(enabled: false, centered: true, font_size: "medium")
      }.freeze,
      "whatsapp" => {
        "shop_name" => block(enabled: true, bold: true, font_size: "medium"),
        "shop_address" => block(enabled: true, font_size: "medium"),
        "shop_cnpj" => block(enabled: true, font_size: "medium"),
        "order_number" => block(enabled: true, bold: true, font_size: "medium"),
        "order_type" => block(enabled: true, bold: true, font_size: "medium"),
        "datetime" => block(enabled: true, font_size: "medium"),
        "customer_name" => block(enabled: true, font_size: "medium"),
        "customer_phone" => block(enabled: true, font_size: "medium"),
        "customer_address" => block(enabled: true, font_size: "medium"),
        "delivery_person" => block(enabled: true, font_size: "medium"),
        "items_title" => block(enabled: true, bold: true, font_size: "medium"),
        "item_quantity_unit" => block(enabled: true, font_size: "medium"),
        "item_name" => block(enabled: true, bold: true, font_size: "medium"),
        "item_unit_price" => block(enabled: true, font_size: "medium"),
        "item_total_price" => block(enabled: true, bold: true, font_size: "medium"),
        "item_steps" => block(enabled: true, font_size: "medium"),
        "item_prepare" => block(enabled: true, font_size: "medium"),
        "item_extras" => block(enabled: true, font_size: "medium"),
        "order_observation" => block(enabled: true, font_size: "medium"),
        "delivery_observation" => block(enabled: true, font_size: "medium"),
        "financial_summary" => block(enabled: true, font_size: "medium"),
        "order_total" => block(enabled: true, bold: true, font_size: "medium"),
        "payment" => block(enabled: true, font_size: "medium"),
        "footer" => block(enabled: true, font_size: "medium")
      }.freeze
    }.freeze

    # Grande só nos itens e só no papel (WhatsApp não tem tamanho)
    def self.font_sizes_for(via, block_key)
      via != "whatsapp" && ITEM_BLOCKS.include?(block_key) ? FONT_SIZES + %w[large] : FONT_SIZES
    end

    def self.resolve(raw)
      source = raw.is_a?(Hash) ? raw.deep_stringify_keys : {}
      VIAS.each_with_object({}) do |via, result|
        via_source = source[via].is_a?(Hash) ? source[via] : {}
        result[via] = BLOCK_ORDER.each_with_object({}) do |block_key, blocks|
          base = DEFAULTS[via][block_key]
          incoming = via_source[block_key].is_a?(Hash) ? via_source[block_key] : {}
          blocks[block_key] = normalize_block(via, block_key, base, incoming)
        end
      end
    end

    def self.validate_raw(raw)
      return [] if raw.blank?
      return [ "layout_config inválido" ] unless raw.is_a?(Hash)

      errors = []
      raw.deep_stringify_keys.each do |via, blocks|
        unless VIAS.include?(via)
          errors << "via de impressão inválida: #{via}"
          next
        end
        unless blocks.is_a?(Hash)
          errors << "configuração da via #{via} inválida"
          next
        end

        blocks.each do |block_key, attrs|
          unless BLOCK_ORDER.include?(block_key)
            errors << "bloco inválido: #{block_key}"
            next
          end
          next unless attrs.is_a?(Hash)

          size = attrs["font_size"]
          sizes = font_sizes_for(via, block_key)
          if size.present? && !sizes.include?(size.to_s)
            errors << "tamanho de fonte inválido em #{via}.#{block_key}: use #{sizes.join(' ou ')}"
          end
        end
      end
      errors
    end

    def self.normalize_block(via, block_key, base, incoming)
      bool = ActiveModel::Type::Boolean.new
      font_size = incoming["font_size"].presence&.to_s
      font_size = base["font_size"] unless font_sizes_for(via, block_key).include?(font_size)

      centered = if NO_CENTER_BLOCKS.include?(block_key)
        false
      elsif incoming.key?("centered")
        bool.cast(incoming["centered"]) == true
      else
        base["centered"]
      end

      {
        "enabled" => incoming.key?("enabled") ? bool.cast(incoming["enabled"]) == true : base["enabled"],
        "bold" => incoming.key?("bold") ? bool.cast(incoming["bold"]) == true : base["bold"],
        "inverted" => incoming.key?("inverted") ? bool.cast(incoming["inverted"]) == true : base["inverted"],
        "centered" => centered,
        "font_size" => font_size
      }
    end
  end
end
