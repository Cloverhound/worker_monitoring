# frozen_string_literal: true

require "active_support"
require "active_support/concern"
require "active_record"

require_relative "worker_monitoring/version"
require_relative "worker_monitoring/configuration"
require_relative "worker_monitoring/log_helper"
require_relative "worker_monitoring/tenant_logging"
require_relative "worker_monitoring/monitorable"
require_relative "worker_monitoring/tenant_monitoring"

require_relative "worker_monitoring/railtie" if defined?(Rails::Railtie)

module WorkerMonitoring
  class Error < StandardError; end
end
