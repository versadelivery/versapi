class ShopPrinterConfig < ApplicationRecord
  AUTOMATION_MODES = %w[manual automatic].freeze
  FONT_SIZES = %w[small medium].freeze
  TRIGGERS = ShopOrderFlowConfig::AVAILABLE_STATUSES.freeze
  PRINT_TARGETS = %w[desktop mobile_bluetooth].freeze
  CONNECTION_TIMEOUT = 20.seconds
  CONNECTION_HEARTBEAT_INTERVAL = 10.seconds
  TEMPLATE_FIELDS = {
    "before_items" => %w[shop_name shop_address shop_document order_number order_datetime order_type delivery_person customer_name customer_phone delivery_address delivery_neighborhood delivery_complement delivery_reference items_title],
    "item_fields" => %w[item_name item_quantity item_unit_price item_preparation item_assembly item_additions item_observation item_subtotal],
    "after_items" => %w[order_observation subtotal delivery_fee discount adjustments total payment_method change_for footer]
  }.freeze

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

  def desktop_connected?
    connected_at?(desktop_last_seen_at)
  end

  def mobile_bluetooth_connected?
    connected_at?(mobile_bluetooth_last_seen_at)
  end

  def connected_for?(target)
    target == "mobile_bluetooth" ? mobile_bluetooth_connected? : desktop_connected?
  end

  def mark_consumer_seen!(consumer)
    column = consumer == "mobile_bluetooth" ? :mobile_bluetooth_last_seen_at : :desktop_last_seen_at
    previous_seen_at = self[column]
    return if previous_seen_at && previous_seen_at > CONNECTION_HEARTBEAT_INTERVAL.ago

    update_column(column, Time.current)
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
