module Shops
  module Interactors
    class LinkReferrer
      include Interactor
      include SentryCapturable

      delegate :shop, :referral_code, to: :context

      def call
        return if referral_code.blank?

        referrer_group = ShopGroup.find_by(referral_code: referral_code)
        return if referrer_group.nil? || referrer_group.id == shop.group_id
        return unless referrer_group.shops.where(approved: true).exists?

        now = Time.current
        shop.group.update!(referred_by_group: referrer_group, referred_at: now)
        shop.update_columns(referred_by_shop_id: referrer_group.primary_shop&.id, referred_at: now)
      rescue StandardError => e
        capture_and_fail!(e)
      end
    end
  end
end
