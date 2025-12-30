module Billing
  module Organizers
    class GenerateCharge
      include Interactor::Organizer

      organize(
        Billing::Interactors::CalculateMonthlyRevenue,
        Billing::Interactors::DetermineBillingTier,
        Billing::Interactors::CreateMonthlyCharge,
        Billing::Interactors::CreateAsaasCustomer,
        Billing::Interactors::CreateAsaasPayment
      )
    end
  end
end
