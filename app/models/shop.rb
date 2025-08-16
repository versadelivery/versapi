class Shop < ApplicationRecord
  extend FriendlyId
  friendly_id :name, use: :slugged

  validates :name, presence: true, uniqueness: true
  validates :cellphone, presence: true, uniqueness: true, length: { minimum: 10 }

  has_one :shop_delivery_config, dependent: :destroy
  has_one :shop_payment_config, dependent: :destroy
  has_one :shop_schedule_config, dependent: :destroy
  has_many :users, dependent: :destroy
  has_many :catalog_groups, dependent: :destroy

  has_one_attached :image

  def is_closed?
    return true unless shop_schedule_config

    # Força o uso do timezone de Brasília
    now = Time.current.in_time_zone('America/Sao_Paulo')
    day_of_week = now.strftime('%A').downcase
    
    # Verifica se hoje está ativo
    active_field = "#{day_of_week}_active"
    return true unless shop_schedule_config.send(active_field)
    
    open_field = "#{day_of_week}_open"
    close_field = "#{day_of_week}_close"
    
    open_time = shop_schedule_config.send(open_field)
    close_time = shop_schedule_config.send(close_field)

    return true if open_time.nil? || close_time.nil?
    
    # Converter para segundos desde meia-noite para comparação mais precisa
    current_seconds = now.seconds_since_midnight
    open_seconds = open_time.seconds_since_midnight
    close_seconds = close_time.seconds_since_midnight
    
    # Log para debug
    Rails.logger.info "Shop Status Debug - #{now.strftime('%Y-%m-%d %H:%M:%S %Z')}"
    Rails.logger.info "Day: #{day_of_week}, Active: #{shop_schedule_config.send(active_field)}"
    Rails.logger.info "Current: #{current_seconds}s, Open: #{open_seconds}s, Close: #{close_seconds}s"
    
    # Se close_seconds < open_seconds, significa que fecha no dia seguinte
    if close_seconds < open_seconds
      # Horário que atravessa meia-noite (ex: 22:00 às 06:00)
      is_closed = current_seconds < open_seconds && current_seconds > close_seconds
    else
      # Horário normal (ex: 08:00 às 18:00)
      is_closed = current_seconds < open_seconds || current_seconds > close_seconds
    end
    
    Rails.logger.info "Shop is #{is_closed ? 'CLOSED' : 'OPEN'}"
    is_closed
  end

  def shop_status
    {
      is_open: !is_closed?,
      current_time: Time.current.in_time_zone('America/Sao_Paulo').strftime('%H:%M'),
      timezone: 'America/Sao_Paulo'
    }
  end
end
