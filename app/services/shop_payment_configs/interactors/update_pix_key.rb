module ShopPaymentConfigs
  module Interactors
    class UpdatePixKey
      include Interactor
      include SentryCapturable

      delegate :shop, :params, to: :context

      def call
        config = shop.shop_payment_config
        return context.fail!(error: "Configuração de pagamento não encontrada") if config.nil?

        validate_otp!(config)

        config.update!(
          pix_key: params[:pix_key],
          pix_key_otp: nil,
          pix_key_otp_expires_at: nil,
          manual_pix_payment_moment: :on_order
        )

        context.shop_payment_config = config.reload
      rescue ActiveRecord::RecordInvalid => e
        capture_and_fail!(e)
      end

      private

      def validate_otp!(config)
        if config.pix_key_otp.blank?
          context.fail!(error: "Nenhum código OTP gerado. Solicite um novo código.")
        end

        if config.pix_key_otp_expires_at.nil? || config.pix_key_otp_expires_at < Time.current
          config.update_columns(pix_key_otp: nil, pix_key_otp_expires_at: nil)
          context.fail!(error: "Código OTP expirado. Solicite um novo código.")
        end

        unless config.pix_key_otp == params[:otp_code].to_s.strip
          context.fail!(error: "Código OTP inválido.")
        end
      end
    end
  end
end
