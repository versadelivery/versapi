module Orders
  module Organizers
    class Update
      include Interactor::Organizer

      organize(
        Orders::Interactors::Find,
        Orders::Interactors::Update
      )
    end
  end
end
