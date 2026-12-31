module Commissions
  module Organizers
    class CreatePayout
      include Interactor::Organizer

      # Repasse e comissões gravam juntos; a trava das linhas vale até o fim da transação.
      around { |organizer| ActiveRecord::Base.transaction { organizer.call } }

      organize(
        Commissions::Interactors::ValidatePayoutRequest,
        Commissions::Interactors::BuildPayout
      )
    end
  end
end
