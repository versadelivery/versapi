Sentry.init do |config|
  config.dsn = ENV.fetch("SENTRY_DSN", "https://a8873076cdd4dbfd4aacd9bd3fb71361@o4511299248979968.ingest.us.sentry.io/4511299250421760")
  config.breadcrumbs_logger = [ :active_support_logger, :http_logger ]
  # Sem corpo, cookies, query string, Authorization nem IP no evento.
  config.send_default_pii = false

  config.traces_sample_rate = 0.2
  config.profiles_sample_rate = 0.2

  config.enabled_environments = %w[production staging]

  # O que ainda leva segredo ou dado de cliente sem PII: cabeçalhos com token, o Referer, os argumentos das
  # tarefas e os parâmetros das requisições e do tempo real (passos do evento, trechos da transação e canal).
  # Sempre devolve o evento, para o erro continuar chegando.
  scrub = lambda do |event, _hint|
    headers = event.request&.headers
    if headers
      headers.reject! { |name, _| name.to_s.match?(/token|authorization|cookie|secret|api-?key/i) }
      headers["Referer"] = headers["Referer"].scrub.split("?", 2).first.to_s if headers["Referer"]
    end

    job = event.contexts[:sidekiq]
    event.contexts[:sidekiq] = job.reject { |key, _| %w[args display_args jobstr].include?(key.to_s) } if job.is_a?(Hash)
    event.extra.delete(:arguments)

    cable = event.contexts["action_cable"]
    event.contexts["action_cable"] = cable.reject { |key, _| %w[params data].include?(key.to_s) } if cable.is_a?(Hash)

    # O `path` das requisições traz a query (telefone na consulta do checkout, endereço digitado na busca)
    clean = lambda do |data|
      data&.delete_if { |key, _| key.to_s == "params" }
      data&.each { |key, value| data[key] = value.scrub.split("?", 2).first.to_s if key.to_s == "path" && value.is_a?(String) }
    end
    event.breadcrumbs&.each { |crumb| clean.call(crumb.data) }
    # Só a transação tem trechos (spans)
    event.spans&.each { |span| clean.call(span[:data]) } if event.respond_to?(:spans)

    event
  end
  config.before_send = scrub
  config.before_send_transaction = scrub
end
