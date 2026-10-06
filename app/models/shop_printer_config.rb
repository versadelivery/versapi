class ShopPrinterConfig < ApplicationRecord
  AUTOMATION_MODES = %w[manual automatic].freeze
  FONT_SIZES = %w[medium large].freeze
  TRIGGERS = ShopOrderFlowConfig::AVAILABLE_STATUSES.freeze

  belongs_to :shop

  validates :shop_id, uniqueness: true
  validates :summary_automation, :complete_automation, inclusion: { in: AUTOMATION_MODES }
  validates :summary_font_size, :complete_font_size, inclusion: { in: FONT_SIZES }
  validates :summary_trigger, :complete_trigger, inclusion: { in: TRIGGERS }
end
