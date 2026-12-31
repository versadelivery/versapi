# Limita o upload de `image` (Active Storage) a formatos comuns e tamanho razoavel:
# os variants rodam no processador de imagem com o arquivo enviado pelo usuario.
module ValidatesImage
  extend ActiveSupport::Concern

  IMAGE_TYPES = %w[image/jpeg image/png image/webp image/heic image/heif].freeze
  HEIC_TYPES = %w[image/heic image/heif].freeze
  IMAGE_MAX_BYTES = 10.megabytes
  # Texto no lugar do arquivo: o Active Storage o lê como id assinado e não reconhece
  INVALID_UPLOAD = "Foto inválida. Escolha o arquivo de novo.".freeze

  included do
    validate :image_must_be_acceptable
  end

  private

  def image_must_be_acceptable
    return unless image.attached?

    errors.add(:image, "deve ser JPG, PNG, WebP ou HEIC") unless image.content_type.in?(IMAGE_TYPES)
    errors.add(:image, "deve ter no máximo 10 MB") if image.byte_size > IMAGE_MAX_BYTES

    return if errors.include?(:image) || image_readable? # arquivo já recusado não é aberto

    heic = "em HEIC " if image.content_type.in?(HEIC_TYPES)
    errors.add(:image, "#{heic}não pôde ser lida; envie em JPG ou PNG")
  end

  # Tipo e nome vêm do cliente, e HEIC ainda depende do libheif do servidor: sem abrir aqui,
  # a foto seria salva e nunca apareceria. Em JPG e WebP o thumbnail de 8px já reduz na leitura.
  def image_readable?
    file = attachment_changes["image"]&.attachable
    return true unless file.respond_to?(:path) # nada novo enviado, ou foto já salva reaproveitada

    require "vips"
    Vips::Image.thumbnail(file.path, 8).avg # avg obriga a decodificar
    true
  rescue Vips::Error
    false
  end
end
