module SuperAdmins
  class BaseController < ApplicationController
    skip_before_action :authenticate_request!, raise: false
    include SuperAdminAuthenticatable
  end
end
