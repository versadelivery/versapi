module Orders
  module Interactors
    # Do "Pronto" em diante (pronto, saiu para entrega ou entregue) o peso, a quantidade, o preço e os itens ficam travados:
    # o pedido já foi separado/pesado, então só o pagamento (forma, valores, baixa) pode mudar.
    class EnsureItemsEditable
      include Interactor

      LOCKED_STATUSES = Order::ITEMS_LOCKED_STATUSES
      ITEM_KEYS = %i[items new_items removed_item_ids].freeze
      MESSAGE = "Pedido pronto, que saiu para entrega ou foi entregue só permite alterar o pagamento".freeze

      delegate :order, :params, to: :context

      def call
        return unless LOCKED_STATUSES.include?(order.status)

        context.fail!(message: MESSAGE) if ITEM_KEYS.any? { |key| params[key].present? }
        # O valor do pedido só muda pelo pagamento (acréscimo/desconto da forma), nunca por um total vindo do cliente
        params.delete(:total)
      end
    end
  end
end
