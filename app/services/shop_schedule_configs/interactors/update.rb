module ShopScheduleConfigs
  module Interactors
    class Update
      include Interactor

      delegate :params, :shop, to: :context

      def call
        context.shop_schedule_config = update_shop_schedule_config
      rescue ActiveRecord::RecordInvalid => e
        context.fail!(error: e.message)
      end

      private

      def update_shop_schedule_config
        processed_params = process_time_params(params)
        shop_schedule_config.update!(processed_params)
        shop_schedule_config.reload
      end

      def process_time_params(params)
        processed = params.dup
        
        # Lista de campos de horário que precisam ser processados
        time_fields = %w[
          sunday_open sunday_close monday_open monday_close
          tuesday_open tuesday_close wednesday_open wednesday_close
          thursday_open thursday_close friday_open friday_close
          saturday_open saturday_close
        ]
        
        time_fields.each do |field|
          if processed[field].present?
            processed[field] = normalize_time(processed[field])
          end
        end
        
        processed
      end

      def normalize_time(time_input)
        return time_input if time_input.is_a?(Time)
        
        # Se é uma string no formato HH:MM, converte para Time na data base de 2000-01-01
        # Isso evita problemas de timezone e garante que apenas a hora importa
        if time_input.match(/^\d{1,2}:\d{2}$/)
          hour, minute = time_input.split(':').map(&:to_i)
          Time.new(2000, 1, 1, hour, minute, 0, 0)
        else
          # Fallback: tenta fazer parse e normaliza para 2000-01-01
          parsed = Time.zone.parse(time_input.to_s)
          Time.new(2000, 1, 1, parsed.hour, parsed.min, 0, 0)
        end
      rescue ArgumentError => e
        Rails.logger.error "Erro ao normalizar horário '#{time_input}': #{e.message}"
        Time.new(2000, 1, 1, 0, 0, 0, 0) # Fallback para meia-noite
      end

      def shop_schedule_config
        @shop_schedule_config ||= shop.shop_schedule_config
      end
    end
  end
end