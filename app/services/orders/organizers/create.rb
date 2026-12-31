module Orders
  module Organizers
    class Create
      include Interactor::Organizer

      organize(
        Orders::Interactors::FindShop,
        Orders::Interactors::ValidateItems,
        Orders::Interactors::ValidatePayment,
        Orders::Interactors::ValidateShopApproval,
        Orders::Interactors::ValidateScheduling,
        Orders::Interactors::ValidateOrderTypeAvailability,
        Orders::Interactors::ValidateDeliveryArea,
        Orders::Interactors::Create,
        Orders::Interactors::CreateAddress,
        Orders::Interactors::CreateItems,
        Orders::Interactors::CalculateItemsTotal,
        Orders::Interactors::CalculateDeliveryFee,
        Orders::Interactors::ConfirmDeliveryFee,
        Orders::Interactors::ApplyCoupon,
        Orders::Interactors::ApplyPickupAdjustment,
        Orders::Interactors::ApplyPaymentMethodAdjustment,
        Orders::Interactors::ValidateMinimumOrder,
        Orders::Interactors::CalculateOrderTotal,
        Orders::Interactors::CreateOrderPayments,
        Orders::Interactors::ApplyChangeFor,
        Orders::Interactors::CreateAsaasPix,
        Orders::Interactors::EnqueueScheduledRelease,
        Orders::Interactors::ApplyInitialState
      )

      # Pedido novo mexe no mesmo registro ~16 vezes (itens, totais, taxa, pagamento...). Em uma transação só,
      # o pedido nasce completo, avisa o painel/cliente uma vez e, se algo falhar no meio, não sobra pedido pela metade.
      def call
        ActiveRecord::Base.transaction { super }
      rescue ActiveRecord::RangeError
        # Valor maior que a coluna aceita: a transação já desfez o pedido
        context.fail!(error: OrderItems::QuantityCheck::OUT_OF_RANGE)
      end
    end
  end
end
