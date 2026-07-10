module Commissions
  class MonitorFraudJob < ApplicationJob
    queue_as :commissions

    CANCELLATION_THRESHOLD = 0.10

    def perform(year: nil, month: nil)
      target = 1.month.ago
      year  ||= target.year
      month ||= target.month

      Shop.where.not(referred_by_shop_id: nil).find_each do |shop|
        check_shop(shop, year, month)
      end
    end

    private

    def check_shop(shop, year, month)
      start_date = Date.new(year, month, 1).beginning_of_day
      end_date   = start_date.end_of_month.end_of_day

      period_orders     = shop.orders.where(created_at: start_date..end_date)
      total_count       = period_orders.count
      cancelled_count   = period_orders.where(status: :cancelled).count

      return if total_count.zero?

      cancellation_rate = cancelled_count.to_f / total_count
      return if cancellation_rate <= CANCELLATION_THRESHOLD

      reason = "Taxa de cancelamento #{(cancellation_rate * 100).round(1)}% em #{month}/#{year} (limite: #{(CANCELLATION_THRESHOLD * 100).to_i}%)"
      shop.block_commissions!(reason)
      Rails.logger.warn("[Commissions] Antifraude: #{shop.name} bloqueada — #{reason}")
    end
  end
end
