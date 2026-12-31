require "rails_helper"

# Roda o initializer de verdade, só trocando o envio por um transporte em memória (sem rede).
RSpec.shared_context "com Sentry em memória" do
  let(:shop) { create(:shop, approved: true) }

  # Dados de um cliente inventado, que não podem aparecer em evento nenhum
  let(:customer_data) { [ "Cliente Sigiloso", "11912345678", "Rua do Segredo", "Observacao sigilosa" ] }

  before do
    allow(Sentry).to receive(:init).and_wrap_original do |init, &setup|
      init.call do |config|
        setup.call(config)
        config.dsn = "http://chave@sentry.invalid/1"
        config.transport.transport_class = Sentry::DummyTransport
        config.enabled_environments = [ "test" ]
        config.traces_sample_rate = 1.0
        config.profiles_sample_rate = nil
        config.background_worker_threads = 0
        config.context_lines = nil # o código do spec, na pilha, traria os próprios segredos de exemplo
      end
    end
    load Rails.root.join("config/initializers/sentry.rb")
  end

  after do
    Sentry.close
    allow(Sentry).to receive(:init).and_call_original
    load Rails.root.join("config/initializers/sentry.rb")
  end

  def events
    Sentry.get_current_client.transport.events
  end

  def sent
    events.map(&:to_h).to_json
  end
end

RSpec.describe "Dados enviados ao Sentry", type: :request do
  include_context "com Sentry em memória"

  let(:password) { "SenhaSecreta#482" }
  let!(:user) { create(:user, shop: shop, email: "dono-secreto@example.com", password: password) }

  def login_that_breaks(headers: {})
    allow(UserSerializer).to receive(:new).and_raise(RuntimeError, "falha de teste")
    expect do
      post "/login", params: { email: user.email, password: password }, headers: headers, as: :json
    end.to raise_error(RuntimeError)
  end

  it "não manda senha nem e-mail no login certo e no errado" do
    post "/login", params: { email: user.email, password: password }, as: :json
    expect(response).to have_http_status(:ok)
    token = response.parsed_body["token"]
    post "/login", params: { email: user.email, password: "Errada#99321" }, as: :json

    expect(events).not_to be_empty
    expect(sent).not_to include(password)
    expect(sent).not_to include("Errada#99321")
    expect(sent).not_to include(user.email)
    expect(sent).not_to include(token)
  end

  it "continua mandando o erro, com classe, rota e pilha, sem senha nem e-mail" do
    login_that_breaks

    error = events.find { |event| event.to_h[:exception] }.to_h
    expect(error[:exception][:values].first[:type]).to eq("RuntimeError")
    expect(error[:exception][:values].first[:stacktrace][:frames]).not_to be_empty
    expect(error[:transaction]).to eq("SessionsController#login")
    expect(error[:request][:url]).to end_with("/login")
    expect(sent).not_to include(password)
    expect(sent).not_to include(user.email)
  end

  it "não manda os tokens de cabeçalho nem os que vêm no endereço" do
    order = create(:order, shop: shop)
    referer = "https://loja.example.com/pedido?order_token=token-no-referer"

    get "/orders/#{order.id}?order_token=token-do-pedido", headers: { "Referer" => referer }
    get "/cable?token=token-do-cabo"
    post "/webhooks/asaas", params: { event: "PING" }, as: :json,
         headers: { "asaas-access-token" => "token-do-asaas" }
    login_that_breaks(headers: { "Authorization" => "Bearer token-da-sessao", "Referer" => referer })

    expect(events.size).to be >= 4
    %w[token-no-referer token-do-pedido token-do-cabo token-do-asaas token-da-sessao].each do |secret|
      expect(sent).not_to include(secret)
    end
    expect(sent).to include("https://loja.example.com/pedido")
  end

  it "não manda os dados do cliente quando a criação do pedido quebra" do
    create(:shop_delivery_config, :fixed, shop: shop, amount: 5.0)
    allow_any_instance_of(Shop).to receive(:is_closed?).and_return(false)
    allow(OrderPrintJobs::EnqueueAutomatic).to receive(:call).and_raise(RuntimeError, "falha de teste")
    item = create(:catalog_item, catalog_group: create(:catalog_group, shop: shop), price: 20.0, price_with_discount: nil)
    name, phone, street, note = customer_data

    expect do
      post "/orders", as: :json, params: { order: {
        shop_id: shop.id, withdrawal: true, payment_method: "cash", customer_name: name, customer_phone: phone,
        observation: note, address: { address: street, number: "1" },
        items: [ { catalog_item_id: item.id, quantity: 1 } ]
      } }
    end.to raise_error(RuntimeError)

    expect(events.map(&:to_h).count { |event| event[:exception] }).to eq(1)
    customer_data.each { |value| expect(sent).not_to include(value) }
    expect(sent).to include("OrdersController", "process_action.action_controller")
  end

  it "não manda o telefone que vai no endereço da consulta do checkout, com erro e sem erro" do
    phone = customer_data[1]
    consult = -> { get "/customers/orders/last_order_info?phone=#{phone}&shop_id=#{shop.id}" }

    consult.call
    expect(response).to have_http_status(:ok)
    allow(Order).to receive(:where).and_raise(RuntimeError, "falha de teste")
    expect { consult.call }.to raise_error(RuntimeError)

    expect(events.map(&:to_h).count { |event| event[:exception] }).to eq(1)
    expect(events.map(&:to_h).count { |event| event[:type] == "transaction" }).to eq(2)
    expect(sent).not_to include(phone)
    expect(sent).to include("/customers/orders/last_order_info")
  end

  it "não manda os argumentos das tarefas em segundo plano (código da chave Pix)" do
    job = {
      "class" => "Sidekiq::ActiveJob::Wrapper", "wrapped" => "ActionMailer::MailDeliveryJob", "jid" => "1",
      "enqueued_at" => Time.now.to_f,
      "args" => [ { "arguments" => [ "ShopMailer", "pix_key_otp", "deliver_now", { "args" => [ "codigo-482913" ] } ] } ]
    }
    failure = RuntimeError.new("falha no envio")

    expect do
      Sentry::Sidekiq::SentryContextServerMiddleware.new.call(nil, job.dup, "default") { raise failure }
    end.to raise_error(failure)
    Sentry::Sidekiq::ErrorHandler.new.call(failure, { context: "Job", job: job, jobstr: job.to_json })
    Sentry::Sidekiq::SentryContextServerMiddleware.new.call(nil, job.dup, "default") { true }

    expect(events.map(&:to_h).count { |event| event[:exception] }).to eq(1)
    expect(events.size).to be >= 3
    expect(sent).not_to include("codigo-482913")
    expect(sent).to include("ActionMailer::MailDeliveryJob")
  end
end

RSpec.describe OrderAdminChannel, type: :channel do
  include_context "com Sentry em memória"

  it "não manda os dados do cliente no edit_order, no erro e na transação" do
    order = create(:order, shop: shop)
    name, phone, street, note = customer_data
    allow(Orders::Organizers::Edit).to receive(:call).and_wrap_original do |edit, **arguments|
      Sentry.capture_exception(RuntimeError.new("falha de teste"))
      edit.call(**arguments)
    end
    stub_connection current_actor: create(:user, shop: shop)
    subscribe initial: "none"

    perform :receive, event: "edit_order",
                      data: { id: order.id, customer_name: name, customer_phone: phone, address: { address: street }, observation: note }

    expect(events.map(&:to_h).count { |event| event[:exception] }).to eq(1)
    expect(events.map(&:to_h).count { |event| event[:type] == "transaction" }).to be >= 1
    customer_data.each { |value| expect(sent).not_to include(value) }
    expect(sent).to include("OrderAdminChannel#receive")
  end
end
