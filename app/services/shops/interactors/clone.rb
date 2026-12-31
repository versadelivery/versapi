module Shops
  module Interactors
    # Clona catálogo completo + configurações operacionais de `source_shop` para `target_shop`.
    # Nunca copia pedidos, clientes, caixa, usuários, entregadores, cupons, mesas ou segredos de pagamento.
    class Clone
      include Interactor
      include SentryCapturable

      delegate :source_shop, :target_shop, to: :context

      BRANDING_ATTRIBUTES = %i[
        welcome_message banner_text banner_active header_color background_color
        group_color catalog_layout accent_color status_text_color
        whatsapp_order_confirmation_template estimated_prep_time estimated_delivery_time
        barcode_not_found_action scale_label_mode scheduling_mode
        scheduling_min_lead_minutes scheduling_max_days scheduling_slot_minutes
        auto_accept_orders business_category
      ].freeze

      PAYMENT_SECRET_COLUMNS = %w[
        id shop_id created_at updated_at
        asaas_api_key asaas_webhook_token asaas_document asaas_pix_customer_id
        pix_key_otp pix_key_otp_expires_at
      ].freeze

      PRINTER_CONNECTION_COLUMNS = %w[
        id shop_id created_at updated_at
        desktop_last_seen_at mobile_bluetooth_last_seen_at desktop_version
      ].freeze

      DELIVERY_EXCLUDED_COLUMNS = %w[
        id shop_id created_at updated_at
        latitude longitude location_address
      ].freeze

      def call
        context.fail!(error: "Loja de origem e destino são obrigatórias") if source_shop.blank? || target_shop.blank?
        context.fail!(error: "Não é possível clonar a própria loja") if source_shop.id == target_shop.id

        ApplicationRecord.transaction do
          clone_branding_and_media
          neighborhood_map = clone_delivery_config
          clone_payment_config
          clone_working_schedules
          clone_order_flow_config
          clone_printer_config
          clone_catalog(neighborhood_map)
        end
      rescue ActiveRecord::RecordInvalid => e
        context.fail!(error: e.record.errors.full_messages.join(", "))
      rescue StandardError => e
        capture_and_fail!(e)
      end

      private

      def clone_branding_and_media
        attrs = BRANDING_ATTRIBUTES.index_with { |attr| source_shop.public_send(attr) }
        target_shop.update!(attrs)

        target_shop.image.attach(source_shop.image.blob) if source_shop.image.attached? && !target_shop.image.attached?
        target_shop.admin_banner.attach(source_shop.admin_banner.blob) if source_shop.admin_banner.attached? && !target_shop.admin_banner.attached?
      end

      def clone_delivery_config
        neighborhood_map = {}
        source_config = source_shop.shop_delivery_config

        unless source_config
          Shops::Interactors::CreateDefaultDeliveryConfig.call!(shop: target_shop)
          return neighborhood_map
        end

        attrs = source_config.attributes.except(*DELIVERY_EXCLUDED_COLUMNS)
        new_config = target_shop.build_shop_delivery_config(attrs)
        new_config.latitude = nil
        new_config.longitude = nil
        new_config.location_address = nil
        new_config.skip_location_validation = true
        new_config.save!

        source_config.shop_delivery_distance_tiers.ordered.each do |tier|
          new_config.shop_delivery_distance_tiers.create!(
            tier.attributes.except("id", "shop_delivery_config_id", "created_at", "updated_at")
          )
        end

        source_config.shop_delivery_neighborhoods.order(:id).each do |neighborhood|
          cloned = new_config.shop_delivery_neighborhoods.create!(
            neighborhood.attributes.except("id", "shop_delivery_config_id", "created_at", "updated_at")
          )
          neighborhood_map[neighborhood.id] = cloned.id
        end

        neighborhood_map
      end

      def clone_payment_config
        source_config = source_shop.shop_payment_config
        unless source_config
          Shops::Interactors::CreateDefaultPaymentConfig.call!(shop: target_shop)
          return
        end

        attrs = source_config.attributes.except(*PAYMENT_SECRET_COLUMNS)
        # Asaas PIX exige chave de API própria por filial; nasce desligado até a filial configurar sua chave
        attrs["asaas_pix"] = false
        target_shop.create_shop_payment_config!(attrs)
      end

      def clone_working_schedules
        schedules = source_shop.shop_working_schedules.includes(:days).order(:id)
        if schedules.empty?
          Shops::Interactors::CreateDefaultWorkingSchedule.call!(shop: target_shop)
          return
        end

        schedules.each do |schedule|
          new_schedule = target_shop.shop_working_schedules.create!(
            name: schedule.name,
            active: schedule.active
          )
          schedule.days.order(:day_of_week).each do |day|
            new_schedule.days.create!(
              day.attributes.except("id", "shop_working_schedule_id", "created_at", "updated_at")
            )
          end
        end
      end

      def clone_order_flow_config
        source_flow = source_shop.shop_order_flow_config
        return unless source_flow

        target_shop.create_shop_order_flow_config!(statuses: source_flow.statuses.deep_dup)
      end

      def clone_printer_config
        source_printer = source_shop.shop_printer_config
        return unless source_printer

        attrs = source_printer.attributes.except(*PRINTER_CONNECTION_COLUMNS)
        config = target_shop.build_shop_printer_config(attrs)
        config.supports_large_font = true
        config.save!
      end

      def clone_catalog(neighborhood_map)
        category_map = clone_categories
        ingredient_map = clone_ingredients
        complement_group_map = clone_complement_groups
        group_map = clone_catalog_groups(category_map)

        clone_catalog_items(
          group_map: group_map,
          complement_group_map: complement_group_map,
          ingredient_map: ingredient_map,
          neighborhood_map: neighborhood_map
        )
      end

      def clone_categories
        map = {}
        source_shop.catalog_categories.order(:id).each do |category|
          cloned = target_shop.catalog_categories.new(
            category.attributes.except("id", "shop_id", "created_at", "updated_at")
          )
          cloned.image.attach(category.image.blob) if category.image.attached?
          cloned.save!
          map[category.id] = cloned.id
        end
        map
      end

      def clone_ingredients
        map = {}
        source_shop.ingredients.order(:id).each do |ingredient|
          cloned = target_shop.ingredients.create!(
            ingredient.attributes.except("id", "shop_id", "created_at", "updated_at")
          )
          map[ingredient.id] = cloned.id
        end
        map
      end

      def clone_complement_groups
        map = {}
        source_shop.catalog_complement_groups.includes(:catalog_complement_options).order(:id).each do |group|
          cloned_group = target_shop.catalog_complement_groups.create!(name: group.name)
          group.catalog_complement_options.each do |option|
            cloned_group.catalog_complement_options.create!(
              option.attributes.except("id", "catalog_complement_group_id", "created_at", "updated_at")
            )
          end
          map[group.id] = cloned_group.id
        end
        map
      end

      def clone_catalog_groups(category_map)
        map = {}
        source_shop.catalog_groups.order(:id).each do |group|
          cloned = target_shop.catalog_groups.create!(
            group.attributes.except("id", "shop_id", "catalog_category_id", "created_at", "updated_at")
                 .merge("catalog_category_id" => category_map[group.catalog_category_id])
          )
          map[group.id] = cloned.id
        end
        map
      end

      def clone_catalog_items(group_map:, complement_group_map:, ingredient_map:, neighborhood_map:)
        items = CatalogItem
                  .where(shop_id: source_shop.id)
                  .includes(
                    :catalog_item_extras,
                    :catalog_item_prepare_methods,
                    { catalog_item_steps: { catalog_item_step_options: { image_attachment: :blob } } },
                    :catalog_items_complement_groups,
                    :catalog_items_ingredients,
                    :catalog_items_free_delivery_neighborhoods,
                    image_attachment: :blob
                  )
                  .order(:id)

        items.each do |item|
          new_group_id = group_map[item.catalog_group_id]
          next unless new_group_id

          attrs = item.attributes.except("id", "shop_id", "catalog_group_id", "created_at", "updated_at")
          new_item = target_shop.catalog_items.new(
            attrs.merge("catalog_group_id" => new_group_id, "step_images_enabled" => item.step_images_enabled)
          )

          if item.image.attached?
            new_item.image.attach(item.image.blob)
          end

          # Remap free delivery neighborhoods before save so validation sees them
          if item.free_delivery_enabled? && item.free_delivery_selected_neighborhoods?
            mapped_neighborhood_ids = item.catalog_items_free_delivery_neighborhoods
                                          .filter_map { |join| neighborhood_map[join.shop_delivery_neighborhood_id] }
            if mapped_neighborhood_ids.any?
              new_item.free_delivery_neighborhood_ids = mapped_neighborhood_ids
            else
              new_item.free_delivery_enabled = false
              new_item.free_delivery_scope = :all_areas
            end
          end

          # Build steps + options before save so activation_requires_price sees required steps
          step_option_blobs = []
          item.catalog_item_steps.each do |step|
            new_step = new_item.catalog_item_steps.build(
              step.attributes.except("id", "catalog_item_id", "created_at", "updated_at")
            )
            step.catalog_item_step_options.each do |option|
              new_option = new_step.catalog_item_step_options.build(
                option.attributes.except("id", "catalog_item_step_id", "created_at", "updated_at")
              )
              step_option_blobs << [ new_option, option.image.blob ] if option.image.attached?
            end
          end

          item.catalog_item_extras.each do |extra|
            new_item.catalog_item_extras.build(
              extra.attributes.except("id", "catalog_item_id", "created_at", "updated_at")
            )
          end

          item.catalog_item_prepare_methods.each do |pm|
            new_item.catalog_item_prepare_methods.build(
              pm.attributes.except("id", "catalog_item_id", "created_at", "updated_at")
            )
          end

          new_item.save!

          step_option_blobs.each do |new_option, blob|
            new_option.image.attach(blob)
          end

          mapped_complement_ids = item.catalog_items_complement_groups
                                      .filter_map { |join| complement_group_map[join.catalog_complement_group_id] }
          new_item.catalog_complement_group_ids = mapped_complement_ids if mapped_complement_ids.any?

          mapped_ingredient_ids = item.catalog_items_ingredients
                                      .filter_map { |join| ingredient_map[join.ingredient_id] }
          new_item.ingredient_ids = mapped_ingredient_ids if mapped_ingredient_ids.any?
        end
      end
    end
  end
end
