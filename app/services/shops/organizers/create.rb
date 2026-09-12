module Shops
  module Organizers
    class Create
      include Interactor::Organizer

      around do |organizer|
        ApplicationRecord.transaction { organizer.call }
      end

      organize(
        Shops::Interactors::Create,
        Shops::Interactors::CreateOwner,
        Shops::Interactors::CreateDefaultDeliveryConfig,
        Shops::Interactors::CreateDefaultWorkingSchedule,
        Shops::Interactors::CreateDefaultPaymentConfig,
        Shops::Interactors::CreateBillingConfig,
        Shops::Interactors::CreateResellerConfig,
        Shops::Interactors::LinkReferrer,
        Auth::Jwt::EncodeToken
      )
    end
  end
end
