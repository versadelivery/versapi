module Customers
  module Organizers
    class Register
      include Interactor::Organizer

      organize(
        Customers::Interactors::Create,
        Auth::Jwt::EncodeToken
      )
    end
  end
end
