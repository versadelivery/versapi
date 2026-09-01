module Shops
  module Interactors
    class Update
      include Interactor
      include SentryCapturable

      delegate :params, :shop, to: :context

      def call
        context.shop = update_shop
        manage_auto_open_job
      rescue StandardError => e
        capture_and_fail!(e)
      end

      private

      def update_shop
        address_changed = params[:address].present? && params[:address] != shop.address
        shop.update!(params)
        regeocode_if_needed if address_changed
        @auto_open_changed = shop.saved_change_to_auto_open_cash_register? ||
                             shop.saved_change_to_auto_open_cash_register_time?
        shop.reload
      end

      def regeocode_if_needed
        return unless shop.shop_delivery_config&.delivery_fee_by_distance?
        # Once a pin is set (manually via the admin map, or by a previous auto-geocode), a
        # later text-only address edit should never silently move it again — the map is now
        # the source of truth. This fallback only fires the first time, while coords are blank.
        return if shop.latitude.present?

        coords = Geocoding::Client.new.geocode(shop.address)
        if coords
          shop.update_columns(latitude: coords[:latitude], longitude: coords[:longitude])
        else
          Sentry.capture_message("Shops::Interactors::Update: failed to re-geocode shop #{shop.id} after address change")
        end
      end

      def manage_auto_open_job
        needs_job = shop.auto_open_cash_register && shop.auto_open_cash_register_time
        missing_job = needs_job && shop.auto_open_cash_register_job_id.blank?

        return unless @auto_open_changed || missing_job

        cancel_existing_job
        schedule_new_job if needs_job
      end

      def cancel_existing_job
        jid = shop.auto_open_cash_register_job_id
        return unless jid

        Sidekiq::ScheduledSet.new.find_job(jid)&.delete
        shop.update_column(:auto_open_cash_register_job_id, nil)
      end

      def schedule_new_job
        next_run = calculate_next_run
        job = CashRegisters::AutoOpenJob.set(wait_until: next_run).perform_later(shop.id)
        shop.update_column(:auto_open_cash_register_job_id, job.provider_job_id)
      end

      def calculate_next_run
        time = shop.auto_open_cash_register_time
        now = Time.current.in_time_zone("America/Sao_Paulo")
        target = now.change(hour: time.hour, min: time.min, sec: 0)
        target += 1.day if target <= now
        target
      end
    end
  end
end
