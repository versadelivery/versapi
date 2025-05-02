module OrderItemSteps
  module Organizers
    class Create
      include Interactor::Organizer

      organize(
        OrderItemSteps::Interactors::FindStep,
        OrderItemSteps::Interactors::FindStepOption,
        OrderItemSteps::Interactors::Create
      )
    end
  end
end
