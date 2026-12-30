class PrintJobsController < ApplicationController
  def create
    order = current_shop.orders.find(params[:id])
    mode = params.require(:receipt_mode)
    config = current_shop.shop_printer_config || current_shop.create_shop_printer_config!
    return render json: { error: "Tipo de impressão inválido" }, status: :unprocessable_entity unless PrintJob::MODES.include?(mode)
    error = print_config_error(config, mode)
    return render json: { error: error }, status: :unprocessable_entity if error

    job = current_shop.print_jobs.create!(
      order: order, receipt_mode: mode, font_size: config.public_send("#{mode}_font_size"), source: "manual"
    )
    render json: { id: job.id, status: job.status }, status: :created
  end

  def next
    consumer = params[:consumer].presence || "desktop"
    return head :bad_request unless %w[desktop mobile_bluetooth].include?(consumer)

    config = current_shop.shop_printer_config || current_shop.create_shop_printer_config!
    connector_version = params[:version].presence || request.headers["X-Connector-Version"].presence
    config.mark_consumer_seen!(consumer, version: connector_version)
    response.set_header("X-Min-Connector-Version", ShopPrinterConfig.min_desktop_connector_version) if consumer == "desktop"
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
        blocks: config.blocks_for(job.receipt_mode),
        template: config.public_send("#{job.receipt_mode}_template")
      },
      order: OrderSerializer.staff(job.order.reload).serializable_hash
    }
  end

  def unprinted
    jobs = current_shop.print_jobs.unprinted.includes(order: :customer).order(created_at: :desc).limit(20)

    render json: jobs.map { |job|
      {
        id: job.id,
        order_id: job.order_id,
        receipt_mode: job.receipt_mode,
        status: job.deliverable? ? "waiting" : "failed",
        error_message: job.error_message,
        created_at: job.created_at,
        customer_name: job.order.customer&.name.presence || job.order.customer_name.presence
      }
    }
  end

  # Rota `retry` (palavra reservada em Ruby). Reusa o mesmo trabalho: criar outro sairia papel duas vezes
  def requeue
    job = current_shop.print_jobs.find(params[:id])

    job.with_lock do
      error = requeue_error(job)
      next render json: { error: error }, status: :unprocessable_entity if error

      # created_at novo: passa no created_after do app e na validade de 12 h
      job.update!(status: "pending", attempts: 0, claimed_at: nil, error_message: nil, created_at: Time.current)
      render json: { id: job.id, status: job.status }
    end
  end

  def complete
    job = current_shop.print_jobs.find(params[:id])
    job.update!(status: "printed", printed_at: Time.current, error_message: nil)
    render json: { status: job.status }
  end

  def fail
    job = current_shop.print_jobs.find(params[:id])
    # Falha atrasada não desfaz o que já saiu no papel
    job.with_lock do
      next if job.status == "printed"

      job.update!(status: job.attempts >= PrintJob::MAX_ATTEMPTS ? "failed" : "pending", error_message: params[:error].to_s.first(1000))
    end
    render json: { status: job.status }
  end

  private

  def requeue_error(job)
    return "Este pedido já foi impresso." if job.status == "printed"
    return "Este pedido está sendo impresso agora. Aguarde um pouco." if job.in_progress?

    print_config_error(current_shop.shop_printer_config || current_shop.create_shop_printer_config!, job.receipt_mode)
  end

  def print_config_error(config, mode)
    return "Impressão desativada" unless config.public_send("#{mode}_enabled")
    return if config.connected_for?(config.print_target)

    config.print_target == "mobile_bluetooth" ? "O app com a impressora Bluetooth não está conectado." : "O Conector Versa não está conectado."
  end

  def claim_next_job(created_after: nil)
    PrintJob.transaction do
      jobs = current_shop.print_jobs.available
      if created_after
        recent_jobs = jobs.where("created_at >= ?", created_after)
        jobs = recent_jobs.or(jobs.where(source: "manual"))
      end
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
