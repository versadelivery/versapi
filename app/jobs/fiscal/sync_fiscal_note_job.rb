module Fiscal
  class SyncFiscalNoteJob < ApplicationJob
    queue_as :fiscal

    def perform(fiscal_note_id)
      note = FiscalNote.find(fiscal_note_id)
      Fiscal::Interactors::SyncFiscalNote.call(fiscal_note: note)
    rescue ActiveRecord::RecordNotFound => e
      Rails.logger.error("[Fiscal] FiscalNote #{fiscal_note_id} não encontrada: #{e.message}")
    end
  end
end
