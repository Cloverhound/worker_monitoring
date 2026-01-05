# frozen_string_literal: true

module WorkerMonitoring
  class Configuration
    attr_accessor :tenant_class, :tenant_foreign_key, :worker_table_name,
                  :run_table_name, :logger, :log_context_formatter

    def initialize
      @tenant_class = nil
      @tenant_foreign_key = :organization_id
      @worker_table_name = :monitored_workers
      @run_table_name = :monitored_worker_runs
      @logger = nil
      @log_context_formatter = ->(tenant) { " - #{tenant.name} (#{tenant.id})" }
    end

    def tenant_enabled?
      tenant_class.present?
    end

    def resolved_tenant_class
      return nil unless tenant_enabled?
      tenant_class.is_a?(String) ? tenant_class.constantize : tenant_class
    end

    def resolved_logger
      @logger || (defined?(Rails) ? Rails.logger : Logger.new($stdout))
    end
  end

  class << self
    def configuration
      @configuration ||= Configuration.new
    end

    def configure
      yield(configuration)
    end

    def reset_configuration!
      @configuration = Configuration.new
    end
  end
end
