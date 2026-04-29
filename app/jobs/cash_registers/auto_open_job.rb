module CashRegisters
  class AutoOpenJob < ApplicationJob
    queue_as :default

    def perform(shop_id)
      shop = Shop.find_by(id: shop_id)
      return unless shop
      return unless shop.auto_open_cash_register
      return unless shop.auto_open_cash_register_time

      if day_active?(shop) && shop.current_cash_register.nil?
        shop.cash_registers.create!
        Rails.logger.info("[CashRegisters] Caixa aberto automaticamente para shop #{shop.id}")
      end

      reschedule(shop)
    end

    private

    def day_active?(shop)
      return true unless shop.shop_schedule_config

      now = Time.current.in_time_zone("America/Sao_Paulo")
      day_of_week = now.strftime("%A").downcase
      shop.shop_schedule_config.send("#{day_of_week}_active") == true
    end

    def reschedule(shop)
      next_run = next_run_time(shop)
      job = self.class.set(wait_until: next_run).perform_later(shop.id)
      shop.update_column(:auto_open_cash_register_job_id, job.provider_job_id)
    end

    def next_run_time(shop)
      time = shop.auto_open_cash_register_time
      now = Time.current.in_time_zone("America/Sao_Paulo")
      target = now.change(hour: time.hour, min: time.min, sec: 0)
      target += 1.day if target <= now
      target
    end
  end
end
