module Reports
  module Interactors
    class CalculateVisitors
      include Interactor
      include SentryCapturable

      # event time is stored in UTC; bucket by São Paulo local time
      LOCAL_EVENT_TIME = "(ahoy_events.time AT TIME ZONE 'UTC' AT TIME ZONE 'America/Sao_Paulo')".freeze

      delegate :shop, :start_date, :end_date, to: :context

      def call
        validate_params!

        parsed_start = Date.parse(start_date)
        parsed_end = Date.parse(end_date)

        context.breakdown = build_breakdown(parsed_start, parsed_end)
        context.summary = build_summary(parsed_start, parsed_end)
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

      def catalog_view_events(range_start, range_end)
        Ahoy::Event
          .where(name: "catalog_view")
          .where("properties->>'shop_id' = ?", shop.id.to_s)
          .where(time: range_start.beginning_of_day..range_end.end_of_day)
      end

      def build_breakdown(range_start, range_end)
        daily_visitors = catalog_view_events(range_start, range_end)
          .joins("INNER JOIN ahoy_visits ON ahoy_visits.id = ahoy_events.visit_id")
          .group("DATE(#{LOCAL_EVENT_TIME})")
          .select("DATE(#{LOCAL_EVENT_TIME}) as day, COUNT(DISTINCT ahoy_visits.visitor_token) as unique_visitors")

        daily_map = daily_visitors.each_with_object({}) do |row, hash|
          hash[row.day.to_date] = row.unique_visitors.to_i
        end

        (range_start..range_end).map do |date|
          {
            date: date.to_s,
            label: date.strftime("%d/%m"),
            unique_visitors: daily_map[date] || 0
          }
        end
      end

      def build_summary(range_start, range_end)
        events_scope = catalog_view_events(range_start, range_end)

        total_unique = events_scope
          .joins("INNER JOIN ahoy_visits ON ahoy_visits.id = ahoy_events.visit_id")
          .select("DISTINCT ahoy_visits.visitor_token")
          .count

        total_orders = shop.orders
          .reported_between(range_start.beginning_of_day, range_end.end_of_day)
          .where.not(status: :cancelled)
          .count

        conversion = total_unique > 0 ? ((total_orders.to_f / total_unique) * 100).round(1) : 0.0

        {
          total_unique_visitors: total_unique,
          total_orders: total_orders,
          conversion_rate_percentage: conversion
        }
      end
    end
  end
end
