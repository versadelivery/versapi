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
    Sentry.capture_exception(exception)
    context.fail!(error: message || exception.message)
  end
end
