# Limita o upload de `image` (Active Storage) a formatos comuns e tamanho razoavel:
# os variants rodam no processador de imagem com o arquivo enviado pelo usuario.
module ValidatesImage
  extend ActiveSupport::Concern

  IMAGE_TYPES = %w[image/jpeg image/png image/webp].freeze
  IMAGE_MAX_BYTES = 10.megabytes

  included do
    validate :image_must_be_acceptable
  end

  private

  def image_must_be_acceptable
    return unless image.attached?

    errors.add(:image, "deve ser JPEG, PNG ou WebP") unless image.content_type.in?(IMAGE_TYPES)
    errors.add(:image, "deve ter no máximo 10 MB") if image.byte_size > IMAGE_MAX_BYTES
  end
end
