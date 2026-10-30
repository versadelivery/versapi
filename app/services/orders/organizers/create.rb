module Orders
  module Organizers
    class Create
      include Interactor::Organizer

      organize(
        Orders::Interactors::FindShop,
        Orders::Interactors::ValidateShopApproval,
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
        Orders::Interactors::CreateAsaasPix
      )
    end
  end
end
