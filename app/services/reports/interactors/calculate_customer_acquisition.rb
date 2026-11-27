module Reports
  module Interactors
    class CalculateCustomerAcquisition
      include Interactor
      include SentryCapturable

      # data do relatório (pago ou entregue) fica em UTC; bucket by São Paulo local time
      LOCAL_PAID_AT = "(#{Order::REPORT_AT_SQL} AT TIME ZONE 'UTC' AT TIME ZONE 'America/Sao_Paulo')".freeze

      delegate :shop, :start_date, :end_date, to: :context

      def call
        validate_params!

        parsed_start = Date.parse(start_date)
        parsed_end = Date.parse(end_date)

        scope = base_scope(parsed_start, parsed_end)

        # Find orders that are the first paid order for each customer
        first_orders = first_order_ids_in_period(parsed_start, parsed_end)

        new_customers_count = first_orders.size
        new_customers_revenue = scope.where(id: first_orders).sum(:total_price).to_f.round(2)

        total_orders = scope.count
        total_customers = unique_customers_count(scope)

        # Daily breakdown of new customer acquisitions
        daily_data = scope
          .where(id: first_orders)
          .group("DATE(#{LOCAL_PAID_AT})")
          .select("DATE(#{LOCAL_PAID_AT}) as day, COUNT(*) as new_count")

        daily_hash = daily_data.each_with_object({}) do |row, hash|
          hash[row.day.to_date] = row.new_count.to_i
        end

        context.breakdown = (parsed_start..parsed_end).map do |date|
          count = daily_hash[date] || 0
          {
            date: date.to_s,
            label: date.strftime("%d/%m"),
            new_customers: count
          }
        end

        returning_count = total_customers - new_customers_count
        returning_count = 0 if returning_count < 0

        context.summary = {
          new_customers: new_customers_count,
          new_customers_revenue: new_customers_revenue,
          returning_customers: returning_count,
          total_orders: total_orders,
          new_customer_percentage: total_customers > 0 ? ((new_customers_count.to_f / total_customers) * 100).round(1) : 0.0,
          average_first_order: new_customers_count > 0 ? (new_customers_revenue / new_customers_count).round(2) : 0.0
        }
      rescue ArgumentError => e
        capture_and_fail!(e, message: "Formato de data inválido: #{e.message}")
      rescue StandardError => e
        capture_and_fail!(e)
      end

      private

      def validate_params!
        context.fail!(error: "Shop é obrigatório") if shop.nil?
        context.fail!(error: "Data de início é obrigatória") if start_date.blank?
        context.fail!(error: "Data de fim é obrigatória") if end_date.blank?
      end

      def base_scope(range_start, range_end)
        shop.orders
            .reported_between(range_start.beginning_of_day, range_end.end_of_day)
            .where.not(status: :cancelled)
      end

      def first_order_ids_in_period(range_start, range_end)
        # For registered customers: find those whose first ever paid order is in this period
        registered_first = shop.orders
          .where.not(customer_id: nil)
          .where.not(status: :cancelled)
          .where("#{Order::REPORT_AT_SQL} IS NOT NULL")
          .group(:customer_id)
          .having("MIN(#{Order::REPORT_AT_SQL}) >= ? AND MIN(#{Order::REPORT_AT_SQL}) <= ?", range_start.beginning_of_day, range_end.end_of_day)
          .pluck(:customer_id)

        registered_order_ids = shop.orders
          .where(customer_id: registered_first)
          .reported_between(range_start.beginning_of_day, range_end.end_of_day)
          .where.not(status: :cancelled)
          .group(:customer_id)
          .minimum(:id)
          .values

        # For manual customers: find those whose first ever paid order (by name+phone) is in this period
        manual_first = shop.orders
          .where(customer_id: nil)
          .where.not(customer_name: [ nil, "" ])
          .where.not(status: :cancelled)
          .where("#{Order::REPORT_AT_SQL} IS NOT NULL")
          .group(:customer_name, :customer_phone)
          .having("MIN(#{Order::REPORT_AT_SQL}) >= ? AND MIN(#{Order::REPORT_AT_SQL}) <= ?", range_start.beginning_of_day, range_end.end_of_day)
          .pluck(:customer_name, :customer_phone)

        manual_order_ids = manual_first.map do |name, phone|
          shop.orders
            .where(customer_id: nil, customer_name: name, customer_phone: phone)
            .reported_between(range_start.beginning_of_day, range_end.end_of_day)
            .where.not(status: :cancelled)
            .order(Arel.sql(Order::REPORT_AT_SQL))
            .limit(1)
            .pluck(:id)
            .first
        end.compact

        registered_order_ids + manual_order_ids
      end

      def unique_customers_count(scope)
        registered = scope.where.not(customer_id: nil).distinct.count(:customer_id)
        manual = scope.where(customer_id: nil).where.not(customer_name: [ nil, "" ]).select(:customer_name, :customer_phone).distinct.count
        registered + manual
      end
    end
  end
end
