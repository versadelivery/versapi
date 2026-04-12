class FiscalNoteSerializer < ApplicationSerializer
  attributes :id, :status, :provider, :provider_id,
             :nfe_number, :nfe_series, :access_key,
             :pdf_url, :xml_url, :error_message,
             :issued_at, :created_at, :updated_at

  attribute :order_id do |object|
    object.order_id
  end

  attribute :order_number do |object|
    "##{object.order_id}"
  end

  attribute :status_label do |object|
    { "pending" => "Pendente", "processing" => "Processando",
      "issued" => "Emitida", "error" => "Erro", "cancelled" => "Cancelada"
    }.fetch(object.status, object.status)
  end
end
