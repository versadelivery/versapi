module Commissions
  module Organizers
    class CreatePayout
      include Interactor::Organizer

      organize(
        Commissions::Interactors::ValidatePayoutRequest,
        Commissions::Interactors::BuildPayout
      )
    end
  end
end
