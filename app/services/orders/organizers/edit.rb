module Orders
  module Organizers
    class Edit
      include Interactor::Organizer

      organize(
        Orders::Interactors::Find,
        Orders::Interactors::RemoveItems,
        Orders::Interactors::EditItems,
        Orders::Interactors::AddItems,
        Orders::Interactors::Update
      )
    end
  end
end
