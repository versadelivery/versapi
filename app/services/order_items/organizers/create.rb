module OrderItems
  module Organizers
    class Create
      include Interactor::Organizer

      organize(
        OrderItems::Interactors::FindCatalogItem,
        OrderItems::Interactors::Create,
        OrderItems::Interactors::CreateExtras,
        OrderItems::Interactors::CreatePrepareMethods,
        OrderItems::Interactors::CreateSteps,
        OrderItems::Interactors::CreateComplements,
        OrderItems::Interactors::CalculateTotal
      )
    end
  end
end
