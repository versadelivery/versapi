module Users
  module Organizers
    class ForgotPassword
      include Interactor::Organizer

      organize(
        Users::Interactors::FindUserByEmail,
        Users::Interactors::GenerateResetToken,
        Users::Interactors::SendResetEmail
      )
    end
  end
end
