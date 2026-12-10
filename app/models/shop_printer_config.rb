class ShopPrinterConfig < ApplicationRecord
  AUTOMATION_MODES = %w[manual automatic].freeze
  FONT_SIZES = %w[small medium].freeze
  TRIGGERS = ShopOrderFlowConfig::AVAILABLE_STATUSES.freeze
  PRINT_TARGETS = %w[desktop mobile_bluetooth].freeze

  belongs_to :shop

  before_validation :normalize_and_sync_layout_config

  validates :shop_id, uniqueness: true
  validates :summary_automation, :complete_automation, inclusion: { in: AUTOMATION_MODES }
  validates :summary_font_size, :complete_font_size, inclusion: { in: FONT_SIZES }
  validates :summary_trigger, :complete_trigger, inclusion: { in: TRIGGERS }
  validates :print_target, inclusion: { in: PRINT_TARGETS }
  validate :validate_layout_config

  def resolved_layout_config
    ShopPrinterConfigs::LayoutSchema.resolve(layout_config)
  end

  def blocks_for(mode)
    resolved_layout_config[mode.to_s] || resolved_layout_config["complete"]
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
end
