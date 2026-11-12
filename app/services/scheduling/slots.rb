module Scheduling
  # Horários em que a loja aceita pedido agendado. É a única fonte da verdade: o site, o PDV e o app só
  # mostram o que esta classe devolve, e o pedido é validado por ela na criação.
  #
  # Regras: dentro do funcionamento da loja (dois turnos, atravessando a meia-noite), de `agora + antecedência
  # mínima` até `agora + antecedência máxima`, de `slot_minutes` em `slot_minutes` a partir da abertura de cada turno.
  # O horário de fechamento em si não é oferecido (não sobra tempo para atender).
  class Slots
    ZONE = Shop::TIME_ZONE

    def self.for_shop(shop, now: Time.current)
      new(shop, now: now).slots
    end

    # `time` é um horário válido para agendar? (inclui o horário de agora para a antecedência mínima)
    def self.valid?(shop, time, now: Time.current)
      time = time.in_time_zone(ZONE)
      return false unless time.sec.zero? && time.usec.zero?

      new(shop, now: now).slots_around(time.to_date).include?(time)
    end

    def initialize(shop, now: Time.current)
      @shop = shop
      @now = now.in_time_zone(ZONE)
    end

    # Todos os horários disponíveis, ordenados
    def slots
      from = @now.to_date
      to = (@now + @shop.scheduling_max_days.days).to_date
      (from..to).flat_map { |date| periods_slots(date) }.select { |slot| within_window?(slot) }.uniq.sort
    end

    # Horários que começam em `date` e no dia anterior (turno que atravessa a meia-noite)
    def slots_around(date)
      ((date - 1)..date).flat_map { |d| periods_slots(d) }.select { |slot| within_window?(slot) }.uniq
    end

    private

    def within_window?(slot)
      slot >= @now + @shop.scheduling_min_lead_minutes.minutes && slot <= @now + @shop.scheduling_max_days.days
    end

    def periods_slots(date)
      midnight = ActiveSupport::TimeZone[ZONE].local(date.year, date.month, date.day)
      step = @shop.scheduling_slot_minutes * 60

      # abre == fecha: a loja considera o período fechado (mesma regra de Shop#open_at?)
      @shop.schedule_periods_on(date).reject { |open_s, close_s| open_s == close_s }.flat_map do |open_s, close_s|
        close_s += 86_400 if close_s < open_s
        (open_s...close_s).step(step).map { |seconds| midnight + seconds }
      end
    end
  end
end
