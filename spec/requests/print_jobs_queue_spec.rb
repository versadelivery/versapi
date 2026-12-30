require "rails_helper"

RSpec.describe "Fila de impressão", type: :request do
  include ActiveSupport::Testing::TimeHelpers

  let(:shop) { create(:shop, approved: true) }
  let(:user) { create(:user, shop: shop) }
  let(:headers) { auth(user) }
  let!(:config) { create(:shop_printer_config, shop: shop, print_target: "desktop", desktop_last_seen_at: Time.current) }

  def auth(who)
    { "Authorization" => "Bearer #{Auth::Jwt::EncodeToken.call(user: who).token}" }
  end

  def job(**attributes)
    create(:print_job, shop: shop, **attributes)
  end

  def claim(**params)
    get "/print_jobs/next", params: { consumer: "desktop", version: "1.1.57" }.merge(params), headers: headers
    response.status == 200 ? response.parsed_body["id"] : nil
  end

  def unprinted_ids
    get "/print_jobs/unprinted", headers: headers
    response.parsed_body.pluck("id")
  end

  it "espera 10, 40, 90 e 160 s entre as tentativas e desiste na quinta (B-01)" do
    print = job

    [ 10, 40, 90, 160 ].each do |seconds|
      expect(claim).to eq(print.id)
      patch "/print_jobs/#{print.id}/fail", params: { error: "sem papel" }, headers: headers
      expect(response.parsed_body["status"]).to eq("pending")

      travel(seconds.seconds - 1.second)
      expect(claim).to be_nil
      travel(2.seconds)
    end

    expect(claim).to eq(print.id)
    patch "/print_jobs/#{print.id}/fail", params: { error: "sem papel" }, headers: headers
    expect(response.parsed_body["status"]).to eq("failed")

    travel 1.hour
    expect(claim).to be_nil
  end

  it "não deixa um pedido falhando travar o próximo (B-02)" do
    failing = job(created_at: 1.minute.ago, attempts: 1, claimed_at: Time.current)
    fresh = job

    expect(claim).to eq(fresh.id)
    expect(failing.reload.status).to eq("pending")
  end

  it "só entrega de novo um reservado depois de 4 minutos (B-03)" do
    print = job(status: "processing", attempts: 1, claimed_at: 3.minutes.ago)

    expect(claim).to be_nil
    print.update!(claimed_at: 5.minutes.ago)
    expect(claim).to eq(print.id)
  end

  it "não entrega trabalho de 13 h, mas mostra em não impressos (B-04)" do
    manual = job(created_at: 13.hours.ago)
    automatic = job(source: "automatic", created_at: 13.hours.ago)

    expect(claim).to be_nil
    expect(claim(created_after: 1.day.ago.iso8601)).to be_nil
    expect(unprinted_ids).to contain_exactly(manual.id, automatic.id)
    expect(response.parsed_body.pluck("status").uniq).to eq([ "failed" ])
  end

  it "continua conectado enquanto imprime sem consultar (B-05)" do
    config.update!(desktop_last_seen_at: 1.minute.ago)
    expect(config.reload.desktop_connected?).to be(false)

    job(status: "processing", attempts: 1, claimed_at: 1.minute.ago)

    expect(config.desktop_connected?).to be(true)
    expect(config.mobile_bluetooth_connected?).to be(false)
  end

  it "lista só o que não saiu, mais novo primeiro (B-06)" do
    failed = job(status: "failed", attempts: 5, claimed_at: 1.minute.ago, error_message: "sem papel", created_at: 2.minutes.ago)
    stuck = job(status: "processing", attempts: 5, claimed_at: 5.minutes.ago, created_at: 6.minutes.ago)
    idle = job(created_at: 11.minutes.ago)

    job(created_at: 1.minute.ago)
    job(status: "printed", created_at: 1.hour.ago)
    job(status: "processing", attempts: 1, claimed_at: 1.minute.ago, created_at: 1.hour.ago)
    job(status: "failed", order: create(:order, shop: shop, status: :cancelled))
    job(status: "failed", created_at: 25.hours.ago)
    create(:print_job, status: "failed")
    replaced = job(status: "failed", created_at: 1.hour.ago)
    job(order: replaced.order)

    expect(unprinted_ids).to eq([ failed.id, stuck.id, idle.id ])
    expect(response.parsed_body.first).to include(
      "order_id" => failed.order_id, "receipt_mode" => "summary", "status" => "failed",
      "error_message" => "sem papel", "customer_name" => nil
    )
    expect(response.parsed_body.last["status"]).to eq("waiting")
  end

  it "traz o nome do cliente e no máximo 20" do
    failed = job(status: "failed", order: create(:order, shop: shop, customer_name: "Cliente Teste"))
    get "/print_jobs/unprinted", headers: headers
    expect(response.parsed_body.first).to include("id" => failed.id, "customer_name" => "Cliente Teste")

    20.times { job(status: "failed") }
    expect(unprinted_ids.size).to eq(20)
  end

  it "reimprime o mesmo trabalho, sem criar outro (B-07)" do
    print = job(status: "failed", attempts: 5, claimed_at: 1.hour.ago, error_message: "sem papel", created_at: 13.hours.ago)

    expect { patch "/print_jobs/#{print.id}/retry", headers: headers }.not_to change(PrintJob, :count)

    expect(response.parsed_body).to eq("id" => print.id, "status" => "pending")
    expect(print.reload).to have_attributes(attempts: 0, claimed_at: nil, error_message: nil)
    expect(claim(created_after: 1.minute.ago.iso8601)).to eq(print.id)
  end

  it "recusa reimpressão com aviso em português e sem mudar nada (B-08)" do
    printed = job(status: "printed")
    printing = job(status: "processing", attempts: 1, claimed_at: Time.current)
    failed = job(status: "failed", attempts: 5)

    {
      printed => "Este pedido já foi impresso.",
      printing => "Este pedido está sendo impresso agora. Aguarde um pouco."
    }.each do |print, message|
      expect { patch "/print_jobs/#{print.id}/retry", headers: headers }.not_to(change { print.reload.attributes })
      expect(response).to have_http_status(:unprocessable_entity)
      expect(response.parsed_body["error"]).to eq(message)
    end

    printing.destroy!
    config.update!(desktop_last_seen_at: 1.hour.ago)
    patch "/print_jobs/#{failed.id}/retry", headers: headers
    expect(response.parsed_body["error"]).to eq("O Conector Versa não está conectado.")

    config.update!(desktop_last_seen_at: Time.current, summary_enabled: false)
    patch "/print_jobs/#{failed.id}/retry", headers: headers
    expect(response.parsed_body["error"]).to eq("Impressão desativada")
    expect(failed.reload).to have_attributes(status: "failed", attempts: 5)
  end

  it "protege as rotas por loja, login e permissão (B-09)" do
    foreign = create(:print_job, status: "failed")
    routes = [ [ :patch, "retry" ], [ :patch, "complete" ], [ :patch, "fail" ] ]

    routes.each do |verb, action|
      send(verb, "/print_jobs/#{foreign.id}/#{action}", headers: headers)
      expect(response).to have_http_status(:not_found)
    end
    expect(unprinted_ids).to be_empty
    expect(foreign.reload.status).to eq("failed")

    own = job(status: "failed")
    stranger = auth(create(:user, shop: shop, role: :employee, permissions: [ "app.access" ]))
    [ [ {}, :unauthorized ], [ stranger, :forbidden ] ].each do |who, status|
      get "/print_jobs/unprinted", headers: who
      expect(response).to have_http_status(status)
      routes.each do |verb, action|
        send(verb, "/print_jobs/#{own.id}/#{action}", headers: who)
        expect(response).to have_http_status(status)
      end
    end
    expect(own.reload.status).to eq("failed")
  end

  it "ignora falha que chega depois do impresso (B-10)" do
    print = job(status: "processing", attempts: 1, claimed_at: Time.current)
    patch "/print_jobs/#{print.id}/complete", headers: headers

    patch "/print_jobs/#{print.id}/fail", params: { error: "atrasado" }, headers: headers

    expect(response.parsed_body["status"]).to eq("printed")
    expect(print.reload).to have_attributes(status: "printed", error_message: nil)
  end
end
