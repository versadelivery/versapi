module Billing
  class GenerateMonthlyChargesJob < ApplicationJob
    queue_as :billing

    def perform(year: nil, month: nil)
      target_date = 1.month.ago
      year ||= target_date.year
      month ||= target_date.month

      Rails.logger.info("[Billing] Iniciando geração de cobranças para #{month}/#{year}")

      Shop.active_billing.find_each do |shop|
        GenerateShopChargeJob.perform_later(shop.id, year, month)
      end

      Rails.logger.info("[Billing] Jobs de cobrança enfileirados para todas as lojas ativas")
    end
  end
end
