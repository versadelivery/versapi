class Customers::SessionsController < CustomersController
  skip_before_action :authenticate_request!, only: [ :register, :login ]

  def register
    result = Customers::Organizers::Register.call(params: register_params)

    if result.success?
      render json: { customer: result.customer, token: result.token }, status: :created
    else
      render json: { error: result.error }, status: :unprocessable_entity
    end
  end

  def login
    result = Customers::Organizers::Login.call(params: login_params)

    if result.success?
      render json: { customer: result.customer, token: result.token }, status: :ok
    else
      render json: { error: result.error }, status: :unprocessable_entity
    end
  end

  private

  def register_params
    params.require(:customer).permit(:email, :name, :cellphone, :password)
  end

  def login_params
    params.require(:customer).permit(:email, :password)
  end
end
