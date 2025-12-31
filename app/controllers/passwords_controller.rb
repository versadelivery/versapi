class PasswordsController < ApplicationController
  skip_before_action :authenticate_request!, only: [ :forgot, :reset ]

  # POST /forgot_password
  # Solicita recuperação de senha
  def forgot
    Users::Organizers::ForgotPassword.call(params: forgot_params)

    # Sempre retornamos sucesso para não revelar se o email existe
    render json: {
      message: "Se o e-mail estiver cadastrado, você receberá instruções para redefinir sua senha."
    }, status: :ok
  end

  # POST /reset_password
  # Redefine a senha com o token
  def reset
    result = Users::Organizers::ResetPassword.call(params: reset_params)

    if result.success?
      render json: { message: "Senha alterada com sucesso!" }, status: :ok
    else
      render json: { error: result.error }, status: :unprocessable_entity
    end
  end

  private

  def forgot_params
    params.permit(:email)
  end

  def reset_params
    params.permit(:token, :password, :password_confirmation)
  end
end
