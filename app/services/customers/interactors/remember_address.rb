module Customers
  module Interactors
    # Guarda o endereço de entrega de um pedido no caderno de endereços do cliente na loja.
    class RememberAddress
      include Interactor

      delegate :order, :address, :set_default, to: :context

      def call
        return if order.customer.blank? || order.withdrawal? || address.blank? || address[:address].blank?

        record = CustomerAddress.find_same(customer: order.customer, shop: order.shop, address: address[:address],
                                           number: address[:number], neighborhood: address[:neighborhood]) ||
                 CustomerAddress.new(customer: order.customer, shop: order.shop)
        record.assign_attributes(address.slice(:address, :number, :neighborhood, :shop_delivery_neighborhood_id,
                                               :complement, :reference, :latitude, :longitude))
        record.is_default = true if ActiveModel::Type::Boolean.new.cast(set_default)
        record.save
      rescue StandardError => e
        # o pedido já foi criado: falha aqui não pode derrubá-lo
        Rails.logger.warn("Endereço do cliente não salvo: #{e.message}")
      end
    end
  end
end
