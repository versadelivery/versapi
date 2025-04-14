module Shops
  module Organizers
    class Create
      include Interactor::Organizer

      organize(
        Shops::Interactors::Create,
        Shops::Interactors::CreateOwner,
        Shops::Interactors::CreateDefaultDeliveryConfig,
        Auth::Jwt::EncodeToken
      )
    end
  end
end
