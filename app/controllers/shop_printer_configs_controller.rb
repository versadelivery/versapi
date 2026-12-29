class ShopPrinterConfigsController < ApplicationController
  def show
    config = current_shop.shop_printer_config || current_shop.create_shop_printer_config!
    render json: ShopPrinterConfigSerializer.new(config)
  end

  def update
    result = ShopPrinterConfigs::Interactors::Update.call(params: printer_config_params, shop: current_shop)

    if result.success?
      render json: ShopPrinterConfigSerializer.new(result.shop_printer_config)
    else
      render json: { error: result.error }, status: :unprocessable_entity
    end
  end

  private

  def printer_config_params
    block_fields = [ :enabled, :bold, :inverted, :centered, :font_size ]
    via_schema = ShopPrinterConfigs::LayoutSchema::BLOCK_ORDER.each_with_object({}) do |block_key, hash|
      hash[block_key.to_sym] = block_fields
    end

    params.require(:shop_printer_config).permit(
      :summary_enabled, :summary_automation, :summary_font_size, :summary_trigger,
      :complete_enabled, :complete_automation, :complete_font_size, :complete_trigger,
      :complete_show_cnpj, :complete_show_address, :complete_show_phone, :print_target, :supports_large_font,
      layout_config: { complete: via_schema, summary: via_schema, whatsapp: via_schema },
      summary_template: [ before_items: [], item_fields: [], after_items: [] ],
      complete_template: [ before_items: [], item_fields: [], after_items: [] ]
    )
  end
end
