module Users
  module Organizers
    class Update
      include Interactor::Organizer

      organize(
        Users::Interactors::Update
      )
    end
  end
end
