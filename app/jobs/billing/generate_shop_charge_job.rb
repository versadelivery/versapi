module Billing
  class GenerateShopChargeJob < ApplicationJob
    queue_as :billing
    retry_on StandardError, wait: :polynomially_longer, attempts: 5

    def perform(shop_id, year, month, group_id: nil)
      group = group_id ? ShopGroup.find(group_id) : Shop.find(shop_id).group
      primary_shop = Shop.find_by(id: shop_id) || group.primary_shop

      result = Billing::Organizers::GenerateCharge.call(
        group: group,
        shop: primary_shop,
        reference_year: year,
        reference_month: month
      )

      if result.success?
        Rails.logger.info("[Billing] Cobrança gerada para grupo #{group.id}: #{result.monthly_charge.id}")
      else
        Rails.logger.error("[Billing] Erro ao gerar cobrança para grupo #{group.id}: #{result.error}")
      end
    end
  end
end
