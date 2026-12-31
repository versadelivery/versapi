module Commissions
  class MonitorFraudJob < ApplicationJob
    queue_as :commissions

    CANCELLATION_THRESHOLD = 0.10

    def perform(year: nil, month: nil)
      target = 1.month.ago
      year  ||= target.year
      month ||= target.month

      ShopGroup.where.not(referred_by_group_id: nil).find_each do |group|
        check_group(group, year, month)
      end
    end

    private

    def check_group(group, year, month)
      start_date = Date.new(year, month, 1).beginning_of_day
      end_date   = start_date.end_of_month.end_of_day

      period_orders   = group.orders.where(created_at: start_date..end_date)
      total_count     = period_orders.count
      cancelled_count = period_orders.where(status: :cancelled).count

      return if total_count.zero?

      cancellation_rate = cancelled_count.to_f / total_count
      return if cancellation_rate <= CANCELLATION_THRESHOLD

      reason = "Taxa de cancelamento #{(cancellation_rate * 100).round(1)}% em #{month}/#{year} (limite: #{(CANCELLATION_THRESHOLD * 100).to_i}%)"
      group.block_commissions!(reason)
      Rails.logger.warn("[Commissions] Antifraude: #{group.name} bloqueado — #{reason}")
    end
  end
end
