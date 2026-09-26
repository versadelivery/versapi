class ShopScheduleConfigSerializer < ApplicationSerializer
  attributes :sunday_active, :monday_active, :tuesday_active,
             :wednesday_active, :thursday_active, :friday_active,
             :saturday_active

  %w[sunday monday tuesday wednesday thursday friday saturday].each do |day|
    attribute :"#{day}_open" do |object|
      object.send(:"#{day}_open")&.strftime("%H:%M")
    end

    attribute :"#{day}_close" do |object|
      object.send(:"#{day}_close")&.strftime("%H:%M")
    end

    attribute :"#{day}_second_open" do |object|
      object.send(:"#{day}_second_open")&.strftime("%H:%M")
    end

    attribute :"#{day}_second_close" do |object|
      object.send(:"#{day}_second_close")&.strftime("%H:%M")
    end
  end
end
