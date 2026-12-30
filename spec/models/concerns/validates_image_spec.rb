require "rails_helper"
require "vips"

RSpec.describe ValidatesImage do
  let(:message) { "não pôde ser lida; envie em JPG ou PNG" }
  let(:tempfiles) { [] } # segura a referência: o GC apagaria o arquivo

  def upload(content, name, type)
    file = Tempfile.new([ "foto", File.extname(name) ], binmode: true)
    tempfiles << file
    file.write(content)
    file.flush
    Rack::Test::UploadedFile.new(file.path, type, original_filename: name)
  end

  def errors_for(model, file)
    record = model.new(image: file)
    record.valid?
    record.errors[:image]
  end

  [ CatalogItemStepOption, CatalogItem, CatalogCategory ].each do |model|
    it "recusa texto com nome .jpg em #{model.name}" do
      expect(errors_for(model, upload("não sou foto", "foto.jpg", "image/jpeg"))).to eq([ message ])
    end
  end

  %w[jpg png webp].each do |ext|
    it "aceita #{ext} válido" do
      pixels = Vips::Image.black(64, 48, bands: 3).copy(interpretation: :srgb).write_to_buffer(".#{ext}")
      type = ext == "jpg" ? "image/jpeg" : "image/#{ext}"

      expect(errors_for(CatalogItemStepOption, upload(pixels, "foto.#{ext}", type))).to be_empty
    end
  end

  it "aceita HEIC válido" do
    file = Rack::Test::UploadedFile.new(Rails.root.join("spec/fixtures/files/test_image.heic"), "image/heic")

    expect(errors_for(CatalogItemStepOption, file)).to be_empty
  end

  it "não abre arquivo já recusado pelo tipo" do
    expect(Vips::Image).not_to receive(:thumbnail)

    errors = errors_for(CatalogItemStepOption, upload("%PDF-1.4", "doc.pdf", "application/pdf"))

    expect(errors).to eq([ "deve ser JPG, PNG, WebP ou HEIC" ])
  end
end
