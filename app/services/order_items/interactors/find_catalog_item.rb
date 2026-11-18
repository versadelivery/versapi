module OrderItems
  module Interactors
    class FindCatalogItem
      include Interactor
      include SentryCapturable

      delegate :order, :item, :shop, to: :context

      def call
        context.catalog_item = catalog_item
        verify_shop_id
        verify_active
        verify_channel_available
        verify_group_active
        verify_category_available
        verify_day_of_week
      rescue Interactor::Failure
        raise
      rescue => e
        capture_and_fail!(e)
      end

      private

      def catalog_item
        CatalogItem.find(item[:catalog_item_id])
      end

      def shop_id
        shop.id
      end

      def verify_shop_id
        return if shop_id_in_item == shop_id

        context.fail!(error: "Item não pertence a esta loja")
      end

      def shop_id_in_item
        context.catalog_item.catalog_group.shop_id
      end

      def verify_active
        return if context.catalog_item.active?

        context.fail!(error: "O item '#{context.catalog_item.name}' está desativado no momento")
      end

      # Pedido de funcionário (PDV) vale a flag do PDV; pedido do cliente vale a do catálogo
      def verify_channel_available
        item = context.catalog_item
        pdv = order&.created_by_user_id.present?
        return if pdv ? item.available_pdv? : item.available_catalog?

        context.fail!(error: "O item '#{item.name}' não está disponível #{pdv ? 'no PDV' : 'no catálogo'}")
      end

      def verify_group_active
        return if context.catalog_item.catalog_group.active?

        context.fail!(error: "A categoria '#{context.catalog_item.catalog_group.name}' está desativada no momento")
      end

      def verify_category_available
        category = context.catalog_item.catalog_group.catalog_category
        return if category.blank?

        context.fail!(error: "A categoria '#{category.name}' está desativada no momento") unless category.active?
        return if category.available_on?(reference_time)

        context.fail!(error: "A categoria '#{category.name}' não está disponível #{availability_day_label}. Disponível: #{category.available_days_label}")
      end

      def verify_day_of_week
        day = reference_time.strftime("%A").downcase
        active_field = "#{day}_active"
        return if context.catalog_item.send(active_field)

        context.fail!(error: "O item '#{context.catalog_item.name}' não está disponível #{availability_day_label}")
      end

      # Pedido agendado vale o dia da entrega, não o de hoje
      def reference_time
        (order&.scheduled_for || Time.current).in_time_zone(Shop::TIME_ZONE)
      end

      def availability_day_label
        order&.scheduled_for ? "no dia agendado" : "hoje"
      end
    end
  end
end
