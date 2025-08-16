class ShopScheduleConfigSerializer < ApplicationSerializer
  attributes :sunday_active, :sunday_open, :sunday_close, 
             :monday_active, :monday_open, :monday_close, 
             :tuesday_active, :tuesday_open, :tuesday_close, 
             :wednesday_active, :wednesday_open, :wednesday_close, 
             :thursday_active, :thursday_open, :thursday_close, 
             :friday_active, :friday_open, :friday_close, 
             :saturday_active, :saturday_open, :saturday_close

end