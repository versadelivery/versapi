module Users
  module Organizers
    class Login
      include Interactor::Organizer

      organize(
        Users::Interactors::FindUser,
        Users::Interactors::AuthenticateUser,
        Users::Interactors::ValidateShopApproval,
        Auth::Jwt::EncodeToken
      )
    end
  end
end
