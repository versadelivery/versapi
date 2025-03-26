module Users
  module Organizers
    class Login
      include Interactor::Organizer

      organize(
        Users::Interactors::FindUser,
        Users::Interactors::AuthenticateUser,
        Auth::Jwt::EncodeToken
      )
    end
  end
end
