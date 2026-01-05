# frozen_string_literal: true

require "digest"

module WorkerMonitoring
  module Monitorable
    extend ActiveSupport::Concern
    include WorkerMonitoring::TenantLogging

    TRIGGER_MANUAL = "manual".freeze
    TRIGGER_SCHEDULED = "scheduled".freeze
    TRIGGER_UNKNOWN = "unknown".freeze

    def init_monitoring(job_name, tenant_id)
      context = {
        job_name: job_name.to_s.dup.freeze,
        tenant_id: tenant_id&.to_i,
        start_time: Time.current.freeze,
        monitoring_initialized: false,
        monitored_worker: nil,
        current_run: nil,
        monitoring_error: nil,
        run_status: nil,
        run_error: nil,
        run_metadata: {},
        sidekiq_jid: sanitize_jid(defined?(jid) ? jid : "manual_#{Time.current.to_i}")
      }

      begin
        if tenant_id && WorkerMonitoring.configuration.tenant_enabled?
          tenant_class = WorkerMonitoring.configuration.resolved_tenant_class
          tenant = tenant_class.find_by(id: tenant_id)

          unless tenant
            logger.error "Tenant not found",
                         job_name: job_name,
                         tenant_id: tenant_id

            context[:monitoring_error] = StandardError.new("Tenant not found")
            context[:monitoring_initialized] = false
            return context
          end

          context[:monitored_worker] = MonitoredWorker.find_or_create_by(
            job: job_name,
            WorkerMonitoring.configuration.tenant_foreign_key => tenant_id
          ) do |mw|
            mw.tenant_name = tenant.name
          end

          context[:tenant] = tenant

          context[:current_run] = context[:monitored_worker].start_run!(
            triggered_by: triggered_by_source,
            sidekiq_jid: sanitize_jid(defined?(jid) ? jid : nil)
          )
        else
          context[:monitored_worker] = MonitoredWorker.find_or_create_by(
            job: job_name,
            WorkerMonitoring.configuration.tenant_foreign_key => nil
          ) do |mw|
            mw.tenant_name = "Global Job"
          end

          context[:current_run] = context[:monitored_worker].start_run!(
            triggered_by: triggered_by_source,
            sidekiq_jid: sanitize_jid(defined?(jid) ? jid : nil)
          )
        end

        context[:monitoring_initialized] = true
        logger.info "Starting worker execution#{tenant_log_context(context[:tenant])}",
                    job_name: job_name,
                    tenant_id: tenant_id
      rescue StandardError => e
        logger.warn "MONITORING_SYSTEM_FAILURE: Failed to initialize worker monitoring",
                    error: e.message,
                    job_name: job_name,
                    tenant_id: tenant_id,
                    error_class: e.class.name,
                    failure_type: "initialization_failed"

        context[:monitoring_error] = e
        context[:monitoring_initialized] = false
      end

      context
    end

    def complete_monitoring(context, status, error: nil, details: nil)
      context[:run_status] = status
      context[:run_error] = error
      context[:monitored_worker_details] = details if details.present?

      if error
        logger.error "Worker failed",
                     job_name: context[:job_name],
                     tenant_id: context[:tenant_id],
                     error: error.message
      else
        logger.info "Worker completed successfully#{tenant_log_context(context[:tenant])}",
                    job_name: context[:job_name],
                    tenant_id: context[:tenant_id]
      end
    end

    def finalize_monitoring(context)
      unless context[:monitoring_initialized]
        logger.error "Monitoring was not properly initialized",
                     job_name: context[:job_name],
                     tenant_id: context[:tenant_id],
                     error: context[:monitoring_error]&.message
        return
      end

      return unless context[:current_run]

      begin
        context[:current_run].complete!(
          status: context[:run_status] || MonitoredWorkerRun::STATUS_FAILED,
          metadata: context[:run_metadata] || {},
          error_details: context[:run_error] ? {
            message: context[:run_error].message,
            class: context[:run_error].class.name,
            backtrace: context[:run_error].backtrace&.first(10) || []
          } : nil
        )

        update_monitored_worker_summary(context)
      rescue StandardError => e
        logger.warn "MONITORING_SYSTEM_FAILURE: Failed to finalize worker monitoring",
                    error: e.message,
                    job_name: context[:job_name],
                    tenant_id: context[:tenant_id],
                    monitored_worker_id: context[:monitored_worker]&.id,
                    failure_type: "finalization_failed"
      end
    end

    private

    def logger
      WorkerMonitoring.configuration.resolved_logger
    end

    def update_monitored_worker_summary(context)
      return unless context[:monitored_worker]

      begin
        context[:monitored_worker].with_lock do
          status = context[:run_status] || MonitoredWorkerRun::STATUS_FAILED
          is_success = (status == MonitoredWorkerRun::STATUS_SUCCESS)
          is_failed = (status == MonitoredWorkerRun::STATUS_FAILED)
          current_time = Time.current

          non_counter_attrs = {
            last_status: status,
            last_execution_time: current_time,
            last_successful_execution_time: (is_success ? current_time : context[:monitored_worker].last_successful_execution_time),
            error: context[:run_error] ? { message: context[:run_error].message } : nil
          }

          if context[:monitored_worker_details].present?
            non_counter_attrs[:details] = context[:monitored_worker_details]
          end

          context[:monitored_worker].update!(non_counter_attrs)

          counter_updates = { total_runs_count: 1 }
          counter_updates[:success_runs_count] = 1 if is_success
          counter_updates[:failed_runs_count] = 1 if is_failed

          MonitoredWorker.update_counters(context[:monitored_worker].id, counter_updates)
        end
      rescue StandardError => e
        logger.warn "MONITORING_SYSTEM_FAILURE: Failed to update monitored worker summary",
                    error: e.message,
                    job_name: context[:job_name],
                    tenant_id: context[:tenant_id],
                    monitored_worker_id: context[:monitored_worker]&.id,
                    failure_type: "summary_update_failed"
      end
    end

    def triggered_by_source
      if defined?(jid) && jid.present?
        TRIGGER_SCHEDULED
      elsif defined?(ARGV) && ARGV.any? { |arg| arg.match?(/manual|console|rake/) }
        TRIGGER_MANUAL
      else
        TRIGGER_UNKNOWN
      end
    end

    def sanitize_jid(jid)
      return nil if jid.nil?
      return jid if jid.start_with?("manual_")

      Digest::SHA256.hexdigest(jid.to_s)[0, 12]
    end
  end
end
