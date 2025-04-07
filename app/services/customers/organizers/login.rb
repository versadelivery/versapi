module Customers
  module Organizers
    class Login
      include Interactor::Organizer

      organize(
        Customers::Interactors::Find,
        Customers::Interactors::Authenticate,
        Auth::Jwt::EncodeToken
      )
    end
  end
end
