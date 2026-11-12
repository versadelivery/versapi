module Customers
  module Interactors
    # Guarda o endereço de entrega de um pedido no caderno de endereços do cliente na loja.
    class RememberAddress
      include Interactor

      delegate :order, :address, :set_default, to: :context

      def call
        return if order.customer.blank? || order.withdrawal?

        Customers::Interactors::SaveAddress.call(customer: order.customer, shop: order.shop, address: address,
                                                 set_default: set_default)
      rescue StandardError => e
        # o pedido já foi criado: falha aqui não pode derrubá-lo
        Rails.logger.warn("Endereço do cliente não salvo: #{e.message}")
      end
    end
  end
end
