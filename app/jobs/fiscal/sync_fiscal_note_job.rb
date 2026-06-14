module Fiscal
  class SyncFiscalNoteJob < ApplicationJob
    queue_as :fiscal
    sidekiq_options retry: 5

    def perform(fiscal_note_id)
      note = FiscalNote.find(fiscal_note_id)
      Fiscal::Interactors::SyncFiscalNote.call(fiscal_note: note)
    rescue ActiveRecord::RecordNotFound
      Rails.logger.info("[Fiscal] SyncFiscalNoteJob ignorado: fiscal_note ##{fiscal_note_id} não existe (fila antiga ou registro apagado).")
    end
  end
end
