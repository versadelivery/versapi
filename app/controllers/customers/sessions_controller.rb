class Customers::SessionsController < CustomersController
  skip_before_action :authenticate_request!, only: [ :register, :login ]

  def register
    result = Customers::Organizers::Register.call(params: register_params)

    if result.success?
      render json: { customer: public_customer(result.customer), token: result.token }, status: :created
    else
      render json: { error: result.error }, status: :unprocessable_entity
    end
  end

  def login
    result = Customers::Organizers::Login.call(params: login_params)

    if result.success?
      render json: { customer: public_customer(result.customer), token: result.token }, status: :ok
    else
      render json: { error: result.error }, status: :unprocessable_entity
    end
  end

  private

  # nunca devolve o hash da senha para o navegador
  def public_customer(customer)
    customer.as_json(only: %i[id name email cellphone blocked created_at])
  end

  def register_params
    params.require(:customer).permit(:email, :name, :cellphone, :password)
  end

  def login_params
    params.require(:customer).permit(:email, :password)
  end
end
