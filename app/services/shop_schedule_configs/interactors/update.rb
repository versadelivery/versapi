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
        
        shop_schedule_config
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
            processed[field] = Time.strptime(processed[field], '%H:%M')
          end
        end
        
        processed
      end

      def shop_schedule_config
        @shop_schedule_config ||= shop.shop_schedule_config
      end
    end
  end
end