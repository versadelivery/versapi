module SuperAdmins
  class DashboardController < ApplicationController
    skip_before_action :authenticate_request!

    def show
      render json: {
        shops: shops_stats,
        billing: billing_stats,
        orders: orders_stats
      }
    end

    private

    def shops_stats
      {
        total: Shop.count,
        pending_approval: Shop.where(approved: false).count,
        approved: Shop.where(approved: true).count,
        delinquent: Shop.delinquent.count,
        active_billing: Shop.active_billing.count,
        new_this_month: Shop.where(created_at: Date.current.all_month).count,
        by_category: Shop.group(:business_category).count
      }
    end

    def billing_stats
      now = Date.current
      current_charges = MonthlyCharge.for_period(now.year, now.month)

      {
        current_month: {
          period: "#{now.month.to_s.rjust(2, '0')}/#{now.year}",
          pending_count: current_charges.pending.count,
          pending_amount: current_charges.pending.sum(:charge_amount).to_f,
          paid_count: current_charges.paid.count,
          paid_amount: current_charges.paid.sum(:charge_amount).to_f,
          overdue_count: current_charges.overdue.count,
          overdue_amount: current_charges.overdue.sum(:charge_amount).to_f,
          cancelled_count: current_charges.cancelled.count,
          mrr: current_charges.paid.sum(:charge_amount).to_f
        },
        total_unpaid_amount: MonthlyCharge.unpaid.sum(:charge_amount).to_f,
        total_paid_amount: MonthlyCharge.paid.sum(:charge_amount).to_f,
        mrr_evolution: mrr_evolution,
        by_tier: current_charges.group(:billing_tier).count
      }
    end

    def mrr_evolution
      6.times.map do |i|
        date = (5 - i).months.ago.to_date
        {
          period: "#{date.month.to_s.rjust(2, '0')}/#{date.year}",
          amount: MonthlyCharge.for_period(date.year, date.month).paid.sum(:charge_amount).to_f
        }
      end
    end

    def orders_stats
      now = Date.current
      month_orders = Order.where(created_at: now.all_month).where.not(status: :cancelled)

      {
        today_count: Order.from_today.count,
        this_month_count: month_orders.count,
        this_month_gmv: month_orders.sum(:total_price).to_f
      }
    end
  end
end
