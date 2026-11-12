module Customers
  module Interactors
    # Grava um endereço no caderno de endereços (customer_addresses) do cliente na loja: única porta de escrita,
    # usada pelo pedido do site/PDV e pelo cadastro do cliente no admin (web e app).
    #
    # context in:  customer, shop, address (hash: address, number, neighborhood, complement, reference, ...
    #              e opcionalmente id para editar um endereço existente), set_default (opcional)
    # context out: address_record (nil quando não há rua informada)
    class SaveAddress
      include Interactor

      ATTRIBUTES = %i[address number neighborhood shop_delivery_neighborhood_id complement reference latitude
                      longitude].freeze

      delegate :customer, :shop, :address, :set_default, to: :context

      def call
        return if customer.blank? || address.blank? || address[:address].blank?

        record = find_record || CustomerAddress.new(customer: customer, shop: shop)
        record.assign_attributes(address.slice(*ATTRIBUTES))
        link_neighborhood(record)
        record.is_default = true if ActiveModel::Type::Boolean.new.cast(set_default)
        context.fail!(error: record.errors.full_messages.to_sentence) unless record.save
        context.address_record = record
      end

      private

      def find_record
        by_id = CustomerAddress.find_by(id: address[:id], customer_id: customer.id, shop_id: shop.id) if address[:id].present?
        by_id || CustomerAddress.find_same(customer: customer, shop: shop, address: address[:address],
                                           number: address[:number], neighborhood: address[:neighborhood])
      end

      # Entrega por bairro cobra pelo cadastro de bairros da loja: liga pelo nome quando o id não veio
      def link_neighborhood(record)
        return if address.key?(:shop_delivery_neighborhood_id) || !record.neighborhood_changed?

        record.shop_delivery_neighborhood = ShopDeliveryNeighborhood
          .joins(:shop_delivery_config).where(shop_delivery_configs: { shop_id: shop.id })
          .find_by("LOWER(shop_delivery_neighborhoods.name) = ?", record.neighborhood.to_s.downcase)
      end
    end
  end
end
