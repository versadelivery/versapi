module Shops
  module Organizers
    class Create
      include Interactor::Organizer

      organize(
        Shops::Interactors::Create,
        Shops::Interactors::CreateOwner,
        Auth::Jwt::EncodeToken
      )
    end
  end
end
