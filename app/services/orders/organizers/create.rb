module Orders
  module Organizers
    class Create
      include Interactor::Organizer

      organize(
        Orders::Interactors::FindShop,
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
        Orders::Interactors::ApplyCoupon,
        Orders::Interactors::ApplyPaymentMethodAdjustment,
        Orders::Interactors::ApplyPickupAdjustment,
        Orders::Interactors::CalculateOrderTotal,
        Orders::Interactors::CreateOrderPayments,
        Orders::Interactors::CreateAsaasPix,
        Orders::Interactors::EnqueueScheduledRelease
      )
    end
  end
end
