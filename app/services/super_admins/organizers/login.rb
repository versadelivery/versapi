module SuperAdmins
  module Organizers
    class Login
      include Interactor::Organizer

      organize(
        SuperAdmins::Interactors::FindSuperAdmin,
        SuperAdmins::Interactors::AuthenticateSuperAdmin,
        Auth::Jwt::EncodeToken
      )
    end
  end
end
