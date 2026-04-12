class FiscalNotesController < ApplicationController
  def index
    notes = current_shop.fiscal_notes.recent.includes(:order)
    render json: FiscalNoteSerializer.new(notes)
  end

  def show
    render json: FiscalNoteSerializer.new(note)
  end

  def retry
    result = Fiscal::Interactors::IssueFiscalNote.call(order: note.order)
    if result.success?
      render json: { ok: true }
    else
      render json: { error: result.error }, status: :unprocessable_entity
    end
  end

  private

  def note
    @note ||= current_shop.fiscal_notes.find(params[:id])
  end
end
