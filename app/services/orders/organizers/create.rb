module Orders
  module Organizers
    class Create
      include Interactor::Organizer

      around do |interactor|
        ActiveRecord::Base.transaction { interactor.call }
      end

      organize(
        Orders::Interactors::FindShop,
        Orders::Interactors::ValidateShopApproval,
        Orders::Interactors::Create,
        Orders::Interactors::CreateAddress,
        Orders::Interactors::CreateItems,
        Orders::Interactors::CalculateItemsTotal,
        Orders::Interactors::CalculateDeliveryFee,
        Orders::Interactors::ApplyCoupon,
        Orders::Interactors::ApplyPaymentMethodAdjustment,
        Orders::Interactors::CalculateOrderTotal,
        Orders::Interactors::CreateAsaasPix
      )
    end
  end
end
