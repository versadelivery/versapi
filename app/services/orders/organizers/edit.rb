module Orders
  module Organizers
    class Edit
      include Interactor::Organizer

      # Tudo ou nada: sem isso, remoções já commitadas permanecem se um passo seguinte falhar
      around { |interactor| ActiveRecord::Base.transaction { interactor.call } }

      organize(
        Orders::Interactors::Find,
        Orders::Interactors::EnsureItemsEditable,
        Orders::Interactors::RemoveItems,
        Orders::Interactors::EditItems,
        Orders::Interactors::AddItems,
        Orders::Interactors::ChangeOrderType,
        Orders::Interactors::Update,
        Orders::Interactors::ChangePayment
      )
    end
  end
end
