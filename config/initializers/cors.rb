# Be sure to restart your server when you modify this file.

# Avoid CORS issues when API is called from the frontend app.
# Handle Cross-Origin Resource Sharing (CORS) in order to accept cross-origin Ajax requests.

# Read more: https://github.com/cyu/rack-cors

Rails.application.config.middleware.insert_before 0, Rack::Cors do
  allow do
    origins(
      "https://versadelivery.com.br",
      "https://www.versadelivery.com.br",
      "https://versafront.vercel.app",
      /\Ahttps:\/\/.*\.vercel\.app\z/,
      /\Ahttps:\/\/.*\.railway\.app\z/,
      "http://localhost:3000",
      # dev: o front pode subir em qualquer porta local (ex.: 3100) sem mexer aqui
      *(Rails.env.development? ? [ /\Ahttp:\/\/localhost:\d+\z/ ] : [])
    )

    resource "*",
      headers: :any,
      methods: [ :get, :post, :put, :patch, :delete, :options, :head ]
  end
end
