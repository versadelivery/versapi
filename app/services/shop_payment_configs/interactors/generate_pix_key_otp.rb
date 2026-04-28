module ShopPaymentConfigs
  module Interactors
    class GeneratePixKeyOtp
      include Interactor
      include SentryCapturable

      delegate :shop, to: :context

      OTP_EXPIRY_MINUTES = 10

      def call
        config = shop.shop_payment_config
        return context.fail!(error: "Configuração de pagamento não encontrada") if config.nil?

        owner = shop.users.find_by(role: :owner)
        return context.fail!(error: "Dono da loja não encontrado") if owner.nil?

        otp_code = generate_otp
        config.update!(
          pix_key_otp: otp_code,
          pix_key_otp_expires_at: OTP_EXPIRY_MINUTES.minutes.from_now
        )

        ShopMailer.pix_key_otp(shop, otp_code).deliver_later
      end

      private

      def generate_otp
        SecureRandom.random_number(100_000..999_999).to_s
      end
    end
  end
end
