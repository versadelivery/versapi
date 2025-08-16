class ShopScheduleConfigSerializer < ApplicationSerializer
  attributes :sunday_active, :sunday_open, :sunday_close, 
             :monday_active, :monday_open, :monday_close, 
             :tuesday_active, :tuesday_open, :tuesday_close, 
             :wednesday_active, :wednesday_open, :wednesday_close, 
             :thursday_active, :thursday_open, :thursday_close, 
             :friday_active, :friday_open, :friday_close, 
             :saturday_active, :saturday_open, :saturday_close

  # Métodos customizados para formatar horários como HH:MM
  %w[sunday monday tuesday wednesday thursday friday saturday].each do |day|
    %w[open close].each do |period|
      define_method "#{day}_#{period}" do
        time_value = object.send("#{day}_#{period}")
        format_time_attribute(time_value)
      end
    end
  end

  private

  def format_time_attribute(time_value)
    return nil if time_value.nil?
    
    # Se for um Time, formata como HH:MM
    if time_value.respond_to?(:strftime)
      time_value.strftime('%H:%M')
    else
      time_value.to_s
    end
  end
end