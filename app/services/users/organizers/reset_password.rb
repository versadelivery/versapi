module Users
  module Organizers
    class ResetPassword
      include Interactor::Organizer

      organize(
        Users::Interactors::ValidateResetToken,
        Users::Interactors::UpdatePassword
      )
    end
  end
end
