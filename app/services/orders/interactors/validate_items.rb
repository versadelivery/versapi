module Orders
  module Interactors
    # Pedido sem itens nunca é criado (a API aceitava `items: []` e gerava pedido de R$ 0,00).
    class ValidateItems
      include Interactor

      def call
        items = context.params[:items]
        context.fail!(error: "Adicione pelo menos um item ao pedido") unless items.is_a?(Array) && items.any?
      end
    end
  end
end
