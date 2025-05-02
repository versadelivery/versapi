module OrderItemExtras
  module Organizers
    class Create
      include Interactor::Organizer

      organize(
        OrderItemExtras::Interactors::FindCatalogItemExtra,
        OrderItemExtras::Interactors::Create
      )
    end
  end
end
