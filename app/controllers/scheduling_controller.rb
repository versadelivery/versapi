# Horários disponíveis para agendar pedido. Público (o checkout do site usa sem login); o PDV usa o mesmo.
# Tudo vem de Scheduling::Slots: o cliente só mostra o que esta resposta traz.
class SchedulingController < ApplicationController
  skip_before_action :authenticate_request!, only: [ :slots ]
  before_action :authenticate_if_present!, only: [ :slots ]

  def slots
    shop = find_shop
    return render json: { error: "Loja não encontrada" }, status: :not_found unless shop

    withdrawal = params.key?(:withdrawal) ? ActiveModel::Type::Boolean.new.cast(params[:withdrawal]) : nil
    allowed = withdrawal.nil? ? !shop.scheduling_disabled? : shop.scheduling_allows?(withdrawal)
    days = allowed ? group_by_day(Scheduling::Slots.for_shop(shop)) : []

    render json: {
      data: {
        mode: shop.scheduling_mode,
        allowed: allowed,
        timezone: Shop::TIME_ZONE,
        min_lead_minutes: shop.scheduling_min_lead_minutes,
        max_days: shop.scheduling_max_days,
        slot_minutes: shop.scheduling_slot_minutes,
        days: days,
        # Só para a equipe da loja (PDV): dias com mais pedidos agendados, que viram atalhos
        popular_dates: current_user && allowed ? popular_dates(shop, days.map { |day| day[:date] }) : []
      }
    }
  end

  private

  def find_shop
    return current_shop if current_user && params[:shop_id].blank?

    Shop.find_by(id: params[:shop_id]) ||
      Shop.find_by(slug: params[:shop_id].to_s) ||
      ShopGroup.friendly.find(params[:shop_id].to_s).primary_shop
  rescue ActiveRecord::RecordNotFound
    nil
  end

  # [{ date: "2026-11-15", slots: ["2026-11-15T18:00:00-03:00", ...] }] no fuso da loja
  def group_by_day(slots)
    slots.group_by { |slot| slot.to_date.iso8601 }.map do |date, day_slots|
      { date: date, slots: day_slots.map(&:iso8601) }
    end
  end

  def popular_dates(shop, available_dates)
    counts = Order.scheduled_pending.where(shop_id: shop.id)
                  .group(Arel.sql("DATE(orders.scheduled_for AT TIME ZONE '#{Shop::TIME_ZONE}')")).count
    counts.map { |date, count| { date: date.to_s, count: count } }
          .select { |entry| available_dates.include?(entry[:date]) }
          .sort_by { |entry| [ -entry[:count], entry[:date] ] }
          .first(4)
  end
end
