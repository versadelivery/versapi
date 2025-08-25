module Orders
  module Organizers
    class Edit
      include Interactor::Organizer

      organize(
        Orders::Interactors::Find,
        Orders::Interactors::EditItems,
        Orders::Interactors::Update
      )
    end
  end
end

