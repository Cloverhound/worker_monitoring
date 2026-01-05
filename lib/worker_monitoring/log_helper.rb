# frozen_string_literal: true

module WorkerMonitoring
  module LogHelper
    extend ActiveSupport::Concern

    private

    def log_info(message, **context)
      if WorkerMonitoring.configuration.structured_logging?
        monitoring_logger.info(message, **context)
      else
        monitoring_logger.info(format_log_message(message, context))
      end
    end

    def log_error(message, **context)
      if WorkerMonitoring.configuration.structured_logging?
        monitoring_logger.error(message, **context)
      else
        monitoring_logger.error(format_log_message(message, context))
      end
    end

    def log_warn(message, **context)
      if WorkerMonitoring.configuration.structured_logging?
        monitoring_logger.warn(message, **context)
      else
        monitoring_logger.warn(format_log_message(message, context))
      end
    end

    def log_debug(message, **context)
      if WorkerMonitoring.configuration.structured_logging?
        monitoring_logger.debug(message, **context)
      else
        monitoring_logger.debug(format_log_message(message, context))
      end
    end

    def format_log_message(message, context)
      return "[WorkerMonitoring] #{message}" if context.empty?
      context_str = context.map { |k, v| "#{k}=#{v}" }.join(" ")
      "[WorkerMonitoring] #{message}: #{context_str}"
    end

    def monitoring_logger
      WorkerMonitoring.configuration.resolved_logger
    end
  end
end
