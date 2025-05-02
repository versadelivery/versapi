module OrderItemPrepareMethods
  module Organizers
    class Create
      include Interactor::Organizer

      organize(
        OrderItemPrepareMethods::Interactors::FindCatalogItemPrepareMethod,
        OrderItemPrepareMethods::Interactors::Create
      )
    end
  end
end
