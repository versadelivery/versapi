module ShopDeliveryConfigs
  module Organizers
    class Update
      include Interactor::Organizer

      organize(
        ShopDeliveryConfigs::Interactors::Update,
        ShopDeliveryConfigs::Interactors::ReplaceDistanceTiers
      )
    end
  end
end
