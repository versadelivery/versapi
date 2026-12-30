class ShopPrinterConfig < ApplicationRecord
  AUTOMATION_MODES = %w[manual automatic].freeze
  FONT_SIZES = %w[small medium].freeze
  TRIGGERS = ShopOrderFlowConfig::AVAILABLE_STATUSES.freeze
  PRINT_TARGETS = %w[desktop mobile_bluetooth].freeze
  CONNECTION_TIMEOUT = 20.seconds
  CONNECTION_HEARTBEAT_INTERVAL = 10.seconds
  DEFAULT_MIN_DESKTOP_CONNECTOR_VERSION = "1.1.57".freeze
  TEMPLATE_FIELDS = {
    "before_items" => %w[shop_name shop_address shop_document order_number order_datetime order_type delivery_person customer_name customer_phone delivery_address delivery_neighborhood delivery_complement delivery_reference items_title],
    "item_fields" => %w[item_name item_quantity item_unit_price item_preparation item_assembly item_additions item_observation item_subtotal],
    "after_items" => %w[order_observation subtotal delivery_fee discount adjustments total payment_method change_for footer]
  }.freeze

  # Só a tela que conhece o tamanho Grande manda isto; não é coluna
  attr_accessor :supports_large_font

  belongs_to :shop

  before_validation :normalize_and_sync_layout_config

  validates :shop_id, uniqueness: true
  validates :summary_automation, :complete_automation, inclusion: { in: AUTOMATION_MODES }
  validates :summary_font_size, :complete_font_size, inclusion: { in: FONT_SIZES }
  validates :summary_trigger, :complete_trigger, inclusion: { in: TRIGGERS }
  validates :print_target, inclusion: { in: PRINT_TARGETS }
  validate :validate_layout_config
  validate :validate_receipt_templates

  def resolved_layout_config
    ShopPrinterConfigs::LayoutSchema.resolve(layout_config)
  end

  def blocks_for(mode)
    resolved_layout_config[mode.to_s] || resolved_layout_config["complete"]
  end

  def self.min_desktop_connector_version
    ENV.fetch("MIN_DESKTOP_CONNECTOR_VERSION", DEFAULT_MIN_DESKTOP_CONNECTOR_VERSION).to_s.strip.presence || DEFAULT_MIN_DESKTOP_CONNECTOR_VERSION
  end

  def self.parse_version(value)
    text = value.to_s.strip.delete_prefix("v")
    return nil unless text.match?(/\A\d+(?:\.\d+)*\z/)

    text.split(".").map(&:to_i)
  end

  def self.version_outdated?(current, minimum = min_desktop_connector_version)
    current_parts = parse_version(current)
    min_parts = parse_version(minimum)
    return false if min_parts.nil?
    return true if current_parts.nil?

    max_len = [ current_parts.length, min_parts.length ].max
    padded_current = current_parts + Array.new(max_len - current_parts.length, 0)
    padded_min = min_parts + Array.new(max_len - min_parts.length, 0)
    (padded_current <=> padded_min).negative?
  end

  def desktop_connected?
    connected_at?(desktop_last_seen_at) || printing_on?("desktop")
  end

  def desktop_update_required?
    return false unless print_target == "desktop"
    return false if desktop_last_seen_at.blank?

    self.class.version_outdated?(desktop_version)
  end

  def mobile_bluetooth_connected?
    connected_at?(mobile_bluetooth_last_seen_at) || printing_on?("mobile_bluetooth")
  end

  def connected_for?(target)
    target == "mobile_bluetooth" ? mobile_bluetooth_connected? : desktop_connected?
  end

  def mark_consumer_seen!(consumer, version: nil)
    if consumer == "mobile_bluetooth"
      previous_seen_at = mobile_bluetooth_last_seen_at
      return if previous_seen_at && previous_seen_at > CONNECTION_HEARTBEAT_INTERVAL.ago

      update_column(:mobile_bluetooth_last_seen_at, Time.current)
      return
    end

    normalized_version = version.to_s.strip.first(32).presence
    version_changed = desktop_version != normalized_version
    return if !version_changed && desktop_last_seen_at && desktop_last_seen_at > CONNECTION_HEARTBEAT_INTERVAL.ago

    update_columns(desktop_last_seen_at: Time.current, desktop_version: normalized_version)
  end

  private

  def validate_layout_config
    ShopPrinterConfigs::LayoutSchema.validate_raw(@raw_layout_config_before_normalize || layout_config).each do |message|
      errors.add(:layout_config, message)
    end
  end

  def normalize_and_sync_layout_config
    @raw_layout_config_before_normalize = layout_config
    return if ShopPrinterConfigs::LayoutSchema.validate_raw(layout_config).any?

    resolved = ShopPrinterConfigs::LayoutSchema.resolve(layout_config)
    keep_delivery_observation_block(resolved)
    keep_large_item_fonts(resolved)

    if will_save_change_to_layout_config?
      self.complete_show_cnpj = resolved.dig("complete", "shop_cnpj", "enabled")
      self.complete_show_address = resolved.dig("complete", "customer_address", "enabled")
      self.complete_show_phone = resolved.dig("complete", "customer_phone", "enabled")
    else
      if will_save_change_to_complete_show_cnpj?
        resolved["complete"]["shop_cnpj"]["enabled"] = complete_show_cnpj == true
      end
      if will_save_change_to_complete_show_address?
        flag = complete_show_address == true
        resolved["complete"]["shop_address"]["enabled"] = flag
        resolved["complete"]["customer_address"]["enabled"] = flag
      end
      if will_save_change_to_complete_show_phone?
        resolved["complete"]["customer_phone"]["enabled"] = complete_show_phone == true
      end
    end

    self.layout_config = resolved
  end

  # Tela antiga não conhece este bloco e salva o layout sem ele: vale o que já estava salvo, não o padrão
  def keep_delivery_observation_block(resolved)
    ShopPrinterConfigs::LayoutSchema::VIAS.each do |via|
      next if layout_config&.dig(via, "delivery_observation")

      saved = layout_config_was&.dig(via, "delivery_observation")
      resolved[via]["delivery_observation"] = saved if saved
    end
  end

  # App e telas antigas não conhecem Grande e devolvem Médio ao salvar: vale o Grande já salvo
  def keep_large_item_fonts(resolved)
    return if ActiveModel::Type::Boolean.new.cast(supports_large_font)

    %w[complete summary].each do |via|
      ShopPrinterConfigs::LayoutSchema::ITEM_BLOCKS.each do |key|
        next unless layout_config_was&.dig(via, key, "font_size") == "large"
        next if layout_config&.dig(via, key, "font_size") == "small"

        resolved[via][key]["font_size"] = "large"
      end
    end
  end

  # Imprimindo um cupom longo o consumidor passa dos 20 s sem consultar
  def printing_on?(target)
    print_target == target && shop.print_jobs.in_progress.exists?
  end

  def connected_at?(timestamp)
    timestamp.present? && timestamp > CONNECTION_TIMEOUT.ago
  end

  def validate_receipt_templates
    { summary_template: summary_template, complete_template: complete_template }.each do |attribute, template|
      unless template.is_a?(Hash)
        errors.add(attribute, "deve ser um objeto de campos")
        next
      end

      TEMPLATE_FIELDS.each do |group, allowed_fields|
        fields = template[group] || template[group.to_sym]
        unless fields.is_a?(Array) && fields.all? { |field| field.is_a?(String) && allowed_fields.include?(field) } && fields.uniq == fields
          errors.add(attribute, "contém campos inválidos em #{group}")
        end
      end
    end
  end
end
