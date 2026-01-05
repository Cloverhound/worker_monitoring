# frozen_string_literal: true

module WorkerMonitoring
  class MonitoredWorker < ActiveRecord::Base
    self.table_name = -> { WorkerMonitoring.configuration.worker_table_name }

    has_many :monitored_worker_runs,
             class_name: "WorkerMonitoring::MonitoredWorkerRun",
             foreign_key: :monitored_worker_id,
             dependent: :destroy

    STATUS_SUCCESS = MonitoredWorkerRun::STATUS_SUCCESS
    STATUS_FAILED = MonitoredWorkerRun::STATUS_FAILED
    STATUS_SKIPPED = MonitoredWorkerRun::STATUS_SKIPPED
    STATUS_RUNNING = MonitoredWorkerRun::STATUS_RUNNING

    scope :active, -> { where.not(last_execution_time: nil) }
    scope :failed, -> { where(last_status: STATUS_FAILED) }
    scope :successful, -> { where(last_status: STATUS_SUCCESS) }

    class << self
      def table_name
        WorkerMonitoring.configuration.worker_table_name.to_s
      end
    end

    def tenant
      return nil unless WorkerMonitoring.configuration.tenant_enabled?

      tenant_fk = WorkerMonitoring.configuration.tenant_foreign_key
      tenant_id = send(tenant_fk)
      return nil unless tenant_id

      WorkerMonitoring.configuration.resolved_tenant_class.find_by(id: tenant_id)
    end

    def recent_runs(limit: 10)
      monitored_worker_runs.recent.limit(limit)
    end

    def success_rate(days_back: 7)
      monitored_worker_runs.success_rate(days_back: days_back)
    end

    def average_duration
      monitored_worker_runs.average_duration_ms
    end

    def last_successful_run
      monitored_worker_runs.successful.recent.first
    end

    def last_failed_run
      monitored_worker_runs.failed.recent.first
    end

    def current_run
      monitored_worker_runs.running.recent.first
    end

    def running?
      current_run.present?
    end

    def start_run!(triggered_by: "scheduled", sidekiq_jid: nil)
      tenant_fk = WorkerMonitoring.configuration.tenant_foreign_key
      tenant_id_value = send(tenant_fk)

      monitored_worker_runs.create!(
        tenant_fk => tenant_id_value,
        job_name: job,
        status: STATUS_RUNNING,
        started_at: Time.current,
        triggered_by: triggered_by,
        sidekiq_jid: sidekiq_jid,
        metadata: {}
      )
    end
  end
end
