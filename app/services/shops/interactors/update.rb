module Shops
  module Interactors
    class Update
      include Interactor
      include SentryCapturable

      delegate :params, :shop, to: :context

      def call
        context.shop = update_shop
        manage_auto_open_job
      rescue ActiveSupport::MessageVerifier::InvalidSignature
        context.fail!(error: ValidatesImage::INVALID_UPLOAD)
      rescue StandardError => e
        capture_and_fail!(e)
      end

      private

      def update_shop
        attributes = params.to_h.symbolize_keys
        if attributes[:name].present? && attributes[:name] != shop.name && attributes[:slug].to_s == shop.slug
          attributes[:slug] = attributes[:name].parameterize
        end

        # O texto livre `address` acompanha os campos estruturados quando só estes mudam
        structured_changed = Shop::ADDRESS_FIELDS.any? { |field| attributes.key?(field) && attributes[field].to_s != shop.public_send(field).to_s }
        address_untouched = !attributes.key?(:address) || attributes[:address].to_s == shop.address.to_s
        if structured_changed && address_untouched
          merged = Shop::ADDRESS_FIELDS.index_with { |field| attributes.key?(field) ? attributes[field] : shop.public_send(field) }
          attributes[:address] = Shop.compose_address(merged)
        end

        remove_banner = ActiveModel::Type::Boolean.new.cast(attributes.delete(:remove_admin_banner))
        # Trocar o banner tem prioridade sobre remover; sem banner próprio a tela usa o padrão
        attributes[:admin_banner] = nil if remove_banner && !attributes[:admin_banner].present?

        shop.update!(attributes)
        @auto_open_changed = shop.saved_change_to_auto_open_cash_register? ||
                             shop.saved_change_to_auto_open_cash_register_time?
        shop.reload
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
