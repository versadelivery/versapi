module Shops
  module Interactors
    class Create
      include Interactor
      include SentryCapturable

      delegate :shop_params, to: :context

      def call
        context.shop = create_shop
        context.group = context.shop.group
        Shops::Geocoder.fill_coordinates(context.shop) if context.shop.latitude.blank? || context.shop.longitude.blank?
      rescue ActiveRecord::RecordInvalid => e
        context.fail!(error: e.record.errors.full_messages.join(", "))
      rescue ActiveSupport::MessageVerifier::InvalidSignature
        context.fail!(error: ValidatesImage::INVALID_UPLOAD)
      rescue StandardError => e
        capture_and_fail!(e)
      end

      private

      def create_shop
        attributes = shop_params.to_h.symbolize_keys
        Shop::ADDRESS_FIELDS.each { |field| attributes[field] = attributes[field].to_s.strip.presence if attributes.key?(field) }
        attributes[:address] = Shop.compose_address(attributes) if attributes[:address].blank?

        raw_name = attributes[:name].to_s.strip
        explicit_slug = attributes[:slug].presence

        ActiveRecord::Base.transaction do
          group = if raw_name.present?
            group_attrs = { name: raw_name }
            group_attrs[:slug] = explicit_slug if explicit_slug.present?
            ShopGroup.create!(group_attrs)
          end

          Shop.create!(
            attributes.merge(
              group: group,
              slug: explicit_slug || group&.slug,
              status: :draft,
              display_order: 0,
              require_address: true
            )
          )
        end
      end
    end
  end
end
