module Shops
  module Interactors
    class Create
      include Interactor
      include SentryCapturable

      delegate :shop_params, to: :context

      def call
        context.shop = create_shop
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

        Shop.create!(attributes.merge(require_address: true))
      end
    end
  end
end
