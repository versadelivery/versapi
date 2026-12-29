module Orders
  module Interactors
    # A rota pode falhar ou voltar entre a prévia e o envio e mudar a taxa. Quando o cliente manda a taxa que viu
    # (`expected_delivery_fee`) e ela não é mais a do servidor, o pedido não nasce: a tela mostra o novo total antes.
    # O valor recebido só é comparado, nunca usado.
    class ConfirmDeliveryFee
      include Interactor
      include SentryCapturable

      delegate :order, :params, :km_delivery, to: :context

      def call
        return if km_delivery.blank? || params[:expected_delivery_fee].blank?

        fee = order.delivery_fee.to_d
        return if fee == params[:expected_delivery_fee].to_s.to_d

        context.fail!(
          error: "A taxa de entrega mudou para R$ #{format('%.2f', fee).tr('.', ',')}. Confira o novo total antes de confirmar",
          error_details: {
            code: "DELIVERY_FEE_CHANGED",
            delivery_fee: fee.to_f,
            distance_km: km_delivery[:distance_km].to_f,
            estimated: km_delivery[:estimated]
          }
        )
      end
    end
  end
end
