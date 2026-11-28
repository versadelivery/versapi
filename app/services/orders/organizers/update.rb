module Orders
  module Organizers
    class Update
      include Interactor::Organizer

      organize(
        Orders::Interactors::Find,
        Orders::Interactors::EnsureItemsEditable,
        Orders::Interactors::Update,
        Orders::Interactors::ChangePayment
      )
    end
  end
end
