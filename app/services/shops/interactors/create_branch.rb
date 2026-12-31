module Shops
  module Interactors
    class CreateBranch
      include Interactor
      include SentryCapturable

      delegate :group, :shop_params, :clone_from_shop_id, to: :context

      def call
        context.fail!(error: "Grupo não encontrado") if group.blank?

        ApplicationRecord.transaction do
          group.with_lock do
            source_shop = resolve_source_shop
            active_count = group.shops.where.not(status: :archived).count
            requires_approval = active_count >= ShopGroup::MAX_AUTO_SHOPS

            shop = create_branch_shop(source_shop: source_shop, requires_approval: requires_approval)

            if source_shop
              clone_result = Shops::Interactors::Clone.call(source_shop: source_shop, target_shop: shop)
              context.fail!(error: clone_result.error) if clone_result.failure?
            else
              create_default_configs(shop)
            end

            context.shop = shop.reload
            context.source_shop = source_shop
            context.requires_approval = requires_approval
          end
        end

        if context.shop.present? && (context.shop.latitude.blank? || context.shop.longitude.blank?)
          Shops::Geocoder.fill_coordinates(context.shop)
          context.shop.reload
        end
      rescue ActiveRecord::RecordInvalid => e
        context.fail!(error: e.record.errors.full_messages.join(", "))
      rescue ActiveRecord::RecordNotUnique
        context.fail!(error: "Já existe uma loja com este nome ou slug neste grupo")
      end

      private

      def resolve_source_shop
        return nil if clone_from_shop_id.blank?

        shop = group.shops.find_by(id: clone_from_shop_id)
        context.fail!(error: "Loja de origem não encontrada neste grupo") unless shop
        shop
      end

      def create_branch_shop(source_shop:, requires_approval:)
        attributes = shop_params.to_h.symbolize_keys
        Shop::ADDRESS_FIELDS.each { |field| attributes[field] = attributes[field].to_s.strip.presence if attributes.key?(field) }
        attributes[:address] = Shop.compose_address(attributes) if attributes[:address].blank? && Shop::ADDRESS_FIELDS.any? { |f| attributes[f].present? }

        primary = source_shop || group.primary_shop
        attributes[:cellphone] = primary&.cellphone if attributes[:cellphone].blank?
        attributes[:business_category] = primary&.business_category if attributes[:business_category].blank? && primary&.business_category.present?
        attributes[:display_order] = (group.shops.maximum(:display_order) || -1) + 1
        attributes[:status] = :draft
        attributes[:approved] = !requires_approval
        attributes[:approved_at] = requires_approval ? nil : Time.current
        attributes[:billing_delinquent] = group.billing_delinquent?
        attributes[:delinquent_since] = group.delinquent_since
        attributes[:commissions_blocked] = group.commissions_blocked?
        attributes[:commissions_blocked_reason] = group.commissions_blocked_reason
        attributes[:commissions_blocked_at] = group.commissions_blocked_at

        group.shops.create!(attributes)
      end

      def create_default_configs(shop)
        Shops::Interactors::CreateDefaultDeliveryConfig.call!(shop: shop)
        Shops::Interactors::CreateDefaultWorkingSchedule.call!(shop: shop)
        Shops::Interactors::CreateDefaultPaymentConfig.call!(shop: shop)
      end
    end
  end
end
