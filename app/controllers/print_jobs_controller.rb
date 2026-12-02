class PrintJobsController < ApplicationController
  def create
    order = current_shop.orders.find(params[:id])
    mode = params.require(:receipt_mode)
    config = current_shop.shop_printer_config || current_shop.create_shop_printer_config!
    return render json: { error: "Tipo de impressão inválido" }, status: :unprocessable_entity unless PrintJob::MODES.include?(mode)
    return render json: { error: "Impressão desativada" }, status: :unprocessable_entity unless config.public_send("#{mode}_enabled")
    return render json: { error: "Impressão manual está configurada no app Bluetooth" }, status: :unprocessable_entity if config.print_target == "mobile_bluetooth"

    job = current_shop.print_jobs.create!(
      order: order, receipt_mode: mode, font_size: config.public_send("#{mode}_font_size"), source: "manual"
    )
    render json: { id: job.id, status: job.status }, status: :created
  end

  def next
    consumer = params[:consumer].presence || "desktop"
    return head :bad_request unless %w[desktop mobile_bluetooth].include?(consumer)

    config = current_shop.shop_printer_config || current_shop.create_shop_printer_config!
    return head :no_content unless config.print_target == consumer

    created_after = parse_created_after
    return render json: { error: "Data inicial inválida" }, status: :bad_request if created_after == :invalid

    job = claim_next_job(created_after: created_after)
    return head :no_content unless job

    render json: {
      id: job.id,
      receipt_mode: job.receipt_mode,
      font_size: job.font_size,
      receipt_options: {
        show_cnpj: config.complete_show_cnpj,
        show_address: config.complete_show_address,
        show_phone: config.complete_show_phone,
        template: config.public_send("#{job.receipt_mode}_template")
      },
      order: OrderSerializer.new(job.order.reload).serializable_hash
    }
  end

  def complete
    job = current_shop.print_jobs.find(params[:id])
    job.update!(status: "printed", printed_at: Time.current, error_message: nil)
    render json: { status: job.status }
  end

  def fail
    job = current_shop.print_jobs.find(params[:id])
    job.update!(status: job.attempts >= 5 ? "failed" : "pending", error_message: params[:error].to_s.first(1000))
    render json: { status: job.status }
  end

  private

  def claim_next_job(created_after: nil)
    PrintJob.transaction do
      jobs = current_shop.print_jobs.available
      jobs = jobs.where("created_at >= ?", created_after) if created_after
      job = jobs.order(:created_at).lock("FOR UPDATE SKIP LOCKED").first
      return unless job

      job.update!(status: "processing", claimed_at: Time.current, attempts: job.attempts + 1)
      job
    end
  end

  def parse_created_after
    return if params[:created_after].blank?

    Time.zone.iso8601(params[:created_after])
  rescue ArgumentError
    :invalid
  end
end
