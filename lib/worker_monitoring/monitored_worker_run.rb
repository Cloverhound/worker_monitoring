# frozen_string_literal: true

module WorkerMonitoring
  class MonitoredWorkerRun < ActiveRecord::Base
    self.table_name = -> { WorkerMonitoring.configuration.run_table_name }

    belongs_to :monitored_worker,
               class_name: "WorkerMonitoring::MonitoredWorker",
               foreign_key: :monitored_worker_id

    STATUS_SUCCESS = "success".freeze
    STATUS_FAILED = "failed".freeze
    STATUS_SKIPPED = "skipped".freeze
    STATUS_RUNNING = "running".freeze

    VALID_STATUSES = [STATUS_SUCCESS, STATUS_FAILED, STATUS_SKIPPED, STATUS_RUNNING].freeze

    validates :status, presence: true, inclusion: { in: VALID_STATUSES }
    validates :started_at, presence: true

    scope :recent, -> { order(started_at: :desc) }
    scope :successful, -> { where(status: STATUS_SUCCESS) }
    scope :failed, -> { where(status: STATUS_FAILED) }
    scope :running, -> { where(status: STATUS_RUNNING) }
    scope :completed, -> { where.not(status: STATUS_RUNNING) }
    scope :in_date_range, ->(start_date, end_date) { where(started_at: start_date..end_date) }

    before_save :calculate_duration

    delegate :job, to: :monitored_worker

    class << self
      def table_name
        WorkerMonitoring.configuration.run_table_name.to_s
      end

      def for_tenant(tenant_id)
        tenant_fk = WorkerMonitoring.configuration.tenant_foreign_key
        where(tenant_fk => tenant_id)
      end

      def for_job(job_name)
        joins(:monitored_worker).where(monitored_workers: { job: job_name })
      end

      def average_duration_ms(job_name: nil, tenant_id: nil)
        scope = completed
        scope = scope.for_job(job_name) if job_name
        scope = scope.for_tenant(tenant_id) if tenant_id
        scope.average(:duration_ms)
      end

      def success_rate(job_name: nil, tenant_id: nil, days_back: 7)
        scope = completed.where("started_at > ?", days_back.days.ago)
        scope = scope.for_job(job_name) if job_name
        scope = scope.for_tenant(tenant_id) if tenant_id

        total = scope.count
        return 0 if total.zero?

        success_count = scope.successful.count
        (success_count.to_f / total * 100).round(2)
      end
    end

    def tenant
      return nil unless WorkerMonitoring.configuration.tenant_enabled?

      tenant_fk = WorkerMonitoring.configuration.tenant_foreign_key
      tenant_id = send(tenant_fk)
      return nil unless tenant_id

      WorkerMonitoring.configuration.resolved_tenant_class.find_by(id: tenant_id)
    end

    def complete!(status:, metadata: {}, error_details: nil)
      self.status = status
      self.completed_at = Time.current
      self.metadata = (self.metadata || {}).merge(metadata || {})

      if error_details.present? && error_details.is_a?(Hash)
        self.error_context = error_details
      end

      save!
    end

    def duration_seconds
      return nil unless duration_ms
      (duration_ms / 1000.0).round(2)
    end

    private

    def calculate_duration
      if completed_at.present? && started_at.present?
        self.duration_ms = ((completed_at - started_at) * 1000).to_i
      end
    end
  end
end
