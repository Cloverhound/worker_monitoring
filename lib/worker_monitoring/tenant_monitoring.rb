# frozen_string_literal: true

module WorkerMonitoring
  module TenantMonitoring
    extend ActiveSupport::Concern

    included do
      include WorkerMonitoring::Monitorable
    end

    def with_tenant_monitoring(job_name, tenant_id, initial_metadata: {})
      tenant = nil
      context = nil

      tenant_class = WorkerMonitoring.configuration.resolved_tenant_class
      tenant = tenant_class.find(tenant_id)
      context = init_monitoring(job_name, tenant.id)
      context[:run_metadata] ||= {}
      context[:run_metadata][:tenant_name] = tenant.name
      context[:run_metadata].merge!(initial_metadata) if initial_metadata.present?

      log_info "Starting #{job_name} for tenant#{tenant_log_context(tenant)}",
               job_name: job_name,
               tenant_id: tenant.id,
               tenant_name: tenant.name

      result = yield tenant, context

      complete_monitoring(context, MonitoredWorkerRun::STATUS_SUCCESS)
      result
    rescue StandardError => e
      log_error "Error running #{job_name} for tenant#{tenant_log_context(tenant)}",
                job_name: job_name,
                tenant_id: tenant&.id,
                tenant_name: tenant&.name,
                error_class: e.class.name,
                error_message: e.message

      complete_monitoring(context, MonitoredWorkerRun::STATUS_FAILED, error: e) if context

      nil
    ensure
      finalize_monitoring(context) if context
    end
  end
end
