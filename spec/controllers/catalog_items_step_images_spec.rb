require "rails_helper"
require "vips"

# Foto por opção das etapas de montagem: payload do editor (web/app) e o que cada canal recebe
RSpec.describe CatalogItemsController, type: :controller do
  include ActiveJob::TestHelper

  let(:shop) { create(:shop, approved: true) }
  let(:user) { create(:user, shop: shop) }
  let(:catalog_group) { create(:catalog_group, shop: shop) }
  let!(:item) { create(:catalog_item, catalog_group: catalog_group, price: 12.0, price_with_discount: nil) }
  let!(:step) { item.catalog_item_steps.create!(name: "Borda", required: true) }
  let!(:first) { step.catalog_item_step_options.create!(name: "Catupiry", price: 3) }
  let!(:second) { step.catalog_item_step_options.create!(name: "Cheddar", price: 4) }

  before do
    result = Auth::Jwt::EncodeToken.call(user: user)
    request.headers["Authorization"] = "Bearer #{result.token}"
  end

  def photo = fixture_file_upload("test_image.jpg", "image/jpeg")

  def attach(option) = option.image.attach(photo)

  # Reenvia a etapa como o editor faz; changes acrescenta campos por opção, extra_options cria opções
  def save_item(changes = {}, extra_options: [], **fields)
    options = step.catalog_item_step_options.reload.map do |option|
      { id: option.id.to_s, name: option.name, price: option.price.to_s }.merge(changes.fetch(option.id, {}))
    end + extra_options

    put :update, params: {
      id: item.id.to_s, name: item.name, price: "12",
      catalog_item_steps_attributes: { "0" => {
        id: step.id.to_s, name: step.name, required: "true",
        catalog_item_step_options_attributes: options.each_with_index.to_h { |option, i| [ i.to_s, option ] }
      } }
    }.merge(fields)
  end

  def options_of(json)
    json.dig("data", "attributes", "steps", "data", 0, "attributes", "options", "data").map { |o| o["attributes"] }
  end

  def serialized_options(params = {})
    options_of(JSON.parse(CatalogItemSerializer.new(CatalogItem.find(item.id), params: params).serializable_hash.to_json))
  end

  it "envia foto em opção existente (só a foto muda) e em opção nova" do
    save_item({ first.id => { image: photo } })
    expect(response).to have_http_status(:ok), response.body
    expect(first.reload.image).to be_attached

    save_item({}, extra_options: [ { name: "Sem borda", price: "0", image: photo } ], step_images_enabled: "true")
    expect(response).to have_http_status(:ok), response.body
    expect(step.catalog_item_step_options.find_by!(name: "Sem borda").image).to be_attached
    expect(options_of(response.parsed_body).map { |o| o["image_url"].present? }).to eq([ true, false, true ])
  end

  it "salvar sem image e sem step_images_enabled mantém foto e chave (app antigo)" do
    item.update!(step_images_enabled: true)
    attach(first)
    blob = first.image.blob

    save_item

    expect(response).to have_http_status(:ok), response.body
    expect(item.reload.step_images_enabled).to be true
    expect(first.reload.image.blob).to eq(blob)
  end

  it 'image "" remove só a foto daquela opção' do
    attach(first)
    attach(second)

    save_item({ first.id => { image: "" } })

    expect(response).to have_http_status(:ok), response.body
    expect(first.reload.image).not_to be_attached
    expect(second.reload.image).to be_attached
  end

  it "trocar a foto substitui a anterior" do
    attach(first)
    old = first.image.blob

    save_item({ first.id => { image: photo } })

    expect(response).to have_http_status(:ok), response.body
    expect(first.reload.image.blob).not_to eq(old)
  end

  it "desligar a chave não remove a foto, e só o admin continua recebendo a URL" do
    item.update!(step_images_enabled: true)
    attach(first)
    expect(serialized_options.first["image_url"]).to include("/rails/active_storage/representations/")

    save_item(step_images_enabled: "false")

    expect(response).to have_http_status(:ok), response.body
    expect(first.reload.image).to be_attached
    expect(serialized_options.first).to include("image_url" => nil)
    expect(serialized_options.first).not_to have_key("image_signed_id")
    expect(serialized_options(admin: true).first["image_url"]).to be_present
    expect(serialized_options(admin: true).first["image_signed_id"]).to be_present
  end

  it "copia a foto pelo image_signed_id, e remover da cópia não apaga a original" do
    attach(first)

    save_item({ second.id => { image: first.image.signed_id } })
    expect(response).to have_http_status(:ok), response.body
    expect(second.reload.image.blob).to eq(first.image.blob)

    perform_enqueued_jobs { save_item({ second.id => { image: "" } }) }

    expect(response).to have_http_status(:ok), response.body
    expect(second.reload.image).not_to be_attached
    blob = first.reload.image.blob
    expect(blob.service.exist?(blob.key)).to be true
  end

  it "recusa arquivo que não é imagem" do
    save_item({ first.id => { image: fixture_file_upload(Rails.root.join("Gemfile"), "text/plain") } })

    expect(response).to have_http_status(:unprocessable_entity)
    expect(response.parsed_body["error"]).to include("Opção da etapa (Foto): deve ser JPG, PNG, WebP ou HEIC")
    expect(first.reload.image).not_to be_attached
  end

  it "recusa texto com nome .jpg" do
    file = Tempfile.new([ "foto", ".jpg" ])
    file.write("não sou foto")
    file.flush

    save_item({ first.id => { image: Rack::Test::UploadedFile.new(file.path, "image/jpeg") } })

    expect(response).to have_http_status(:unprocessable_entity)
    expect(response.parsed_body["error"]).to include("Opção da etapa (Foto): não pôde ser lida; envie em JPG ou PNG")
    expect(first.reload.image).not_to be_attached
  end

  it "recusa HEIC que o servidor não consegue ler" do
    file = Tempfile.new([ "foto", ".heic" ], binmode: true)
    file.write("\x00\x00\x00\x18ftypheic\x00\x00\x00\x00mif1heic".b)
    file.flush
    allow(Vips::Image).to receive(:thumbnail).and_raise(Vips::Error)

    save_item({ first.id => { image: Rack::Test::UploadedFile.new(file.path, "image/heic") } })

    expect(response).to have_http_status(:unprocessable_entity)
    expect(response.parsed_body["error"]).to include("Opção da etapa (Foto): em HEIC não pôde ser lida; envie em JPG ou PNG")
    expect(first.reload.image).not_to be_attached
  end

  it "show traz a opção inativa; a loja pública não" do
    second.update!(active: false)

    get :show, params: { id: item.id }

    expect(options_of(response.parsed_body).map { |o| o["name"] }).to eq([ "Catupiry", "Cheddar" ])
    public_item = CatalogGroupSerializer.new(CatalogGroup.find(catalog_group.id)).serializable_hash.to_json
    expect(public_item).to include("Catupiry")
    expect(public_item).not_to include("Cheddar")
  end

  it "o cardápio não faz uma consulta por foto" do
    item.update!(step_images_enabled: true)
    attach(first)
    second.destroy!

    count = lambda do
      queries = 0
      counter = ->(*, payload) { queries += 1 unless %w[SCHEMA TRANSACTION].include?(payload[:name]) }
      ActiveSupport::Notifications.subscribed(counter, "sql.active_record") do
        CatalogGroupSerializer.new(CatalogGroup.find(catalog_group.id)).serializable_hash.to_json
      end
      queries
    end

    with_one = count.call
    4.times { |i| attach(step.catalog_item_step_options.create!(name: "Extra #{i}", price: 1)) }

    expect(count.call).to eq(with_one)
  end
end
