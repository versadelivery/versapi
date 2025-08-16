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

    now = Time.current
    day_of_week = now.strftime('%A').downcase
    
    # Verifica se hoje está ativo
    active_field = "#{day_of_week}_active"
    return true unless shop_schedule_config.send(active_field)
    
    open_field = "#{day_of_week}_open"
    close_field = "#{day_of_week}_close"
    
    open_time = shop_schedule_config.send(open_field)
    close_time = shop_schedule_config.send(close_field)


    return true if open_time.nil? || close_time.nil?
    
    current_time = now.seconds_since_midnight
    open_seconds = open_time.seconds_since_midnight
    close_seconds = close_time.seconds_since_midnight
    
    if close_seconds > open_seconds
      current_time < open_seconds || current_time > close_seconds
    else
      current_time < open_seconds && current_time > close_seconds
    end
  end
end
