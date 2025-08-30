module Users
  module Organizers
    class Create
      include Interactor::Organizer

      organize(
        Users::Interactors::Create
      )
    end
  end
end
