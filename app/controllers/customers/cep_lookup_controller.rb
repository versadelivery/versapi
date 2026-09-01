class Customers::CepLookupController < CustomersController
  skip_before_action :authenticate_request!, only: [ :show ]

  def show
    result = Geocoding::ViaCepClient.new.lookup(params[:id])

    if result
      render json: result
    else
      render json: { error: "CEP não encontrado" }, status: :not_found
    end
  end
end
