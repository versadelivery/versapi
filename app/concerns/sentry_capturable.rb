module SentryCapturable
  extend ActiveSupport::Concern

  included do
    around do |interactor|
      interactor.call
    rescue Interactor::Failure
      raise
    rescue StandardError => e
      Sentry.capture_exception(e)
      raise
    end
  end

  def capture_and_fail!(exception, message: nil)
    # context.fail! dentro do mesmo begin cai neste rescue: a falha já está registrada com a mensagem
    # certa. Refazer o fail! com exception.message devolvia o Interactor::Context inteiro (inspect)
    # como texto de erro, com os objetos do contexto (loja, usuário...) no JSON da resposta.
    raise exception if exception.is_a?(Interactor::Failure)

    Sentry.capture_exception(exception)
    context.fail!(error: message || exception.message)
  end
end
