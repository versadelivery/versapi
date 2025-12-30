module Billing
  class GenerateShopChargeJob < ApplicationJob
    queue_as :billing
    retry_on StandardError, wait: :polynomially_longer, attempts: 5

    def perform(shop_id, year, month)
      shop = Shop.find(shop_id)

      result = Billing::Organizers::GenerateCharge.call(
        shop: shop,
        reference_year: year,
        reference_month: month
      )

      if result.success?
        Rails.logger.info("[Billing] Cobranca gerada para shop #{shop_id}: #{result.monthly_charge.id}")
      else
        Rails.logger.error("[Billing] Erro ao gerar cobranca para shop #{shop_id}: #{result.error}")
      end
    end
  end
end
