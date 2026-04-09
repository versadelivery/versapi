module Delivery
  class BaseController < ActionController::API
    include DeliveryPersonAuthenticatable
  end
end
