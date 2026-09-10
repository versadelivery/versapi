module Shops
  module Interactors
    class LinkReferrer
      include Interactor
      include SentryCapturable

      delegate :shop, :referral_code, to: :context

      def call
        return if referral_code.blank?

        referrer = Shop.find_by(referral_code: referral_code, approved: true)
        return if referrer.nil? || referrer.id == shop.id

        shop.update!(referred_by_shop: referrer, referred_at: Time.current)
      rescue StandardError => e
        capture_and_fail!(e)
      end
    end
  end
end
