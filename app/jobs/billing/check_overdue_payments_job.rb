module Billing
  class CheckOverduePaymentsJob < ApplicationJob
    queue_as :billing

    def perform
      today = Date.current

      mark_overdue_charges(today)
      block_delinquent_shops
    end

    private

    def mark_overdue_charges(today)
      count = 0
      MonthlyCharge.pending.where("due_date < ?", today).find_each do |charge|
        charge.mark_as_overdue!
        count += 1
      end
      Rails.logger.info("[Billing] #{count} cobranças marcadas como overdue")
    end

    def block_delinquent_shops
      count = 0
      MonthlyCharge.overdue_for_blocking.includes(:group, :shop).find_each do |charge|
        group = charge.group
        next if group.nil? || group.billing_delinquent?

        Billing::Interactors::BlockDelinquentShop.call(
          group: group,
          shop: charge.shop,
          monthly_charge: charge
        )
        count += 1
      end
      Rails.logger.info("[Billing] #{count} lojas bloqueadas por inadimplência")
    end
  end
end
