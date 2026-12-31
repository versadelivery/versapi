module Billing
  class GenerateMonthlyChargesJob < ApplicationJob
    queue_as :billing

    def perform(year: nil, month: nil)
      target_date = 1.month.ago
      year ||= target_date.year
      month ||= target_date.month

      Rails.logger.info("[Billing] Iniciando geração de cobranças para #{month}/#{year}")

      ShopGroup.active_billing.find_each do |group|
        primary_shop_id = group.primary_shop&.id
        next unless primary_shop_id

        GenerateShopChargeJob.perform_later(primary_shop_id, year, month, group_id: group.id)
      end

      Rails.logger.info("[Billing] Jobs de cobrança enfileirados para todos os grupos ativos")
    end
  end
end
