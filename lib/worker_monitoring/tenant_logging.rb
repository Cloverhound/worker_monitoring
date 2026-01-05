# frozen_string_literal: true

module WorkerMonitoring
  module TenantLogging
    extend ActiveSupport::Concern

    def tenant_log_context(tenant)
      TenantLogging.format_tenant_context(tenant)
    end

    def cached_tenant_log_context(tenant, force_refresh: false)
      return @tenant_context if @tenant_context && !force_refresh
      @tenant_context = tenant_log_context(tenant)
    end

    module ClassMethods
      def tenant_log_context(tenant)
        TenantLogging.format_tenant_context(tenant)
      end
    end

    def self.format_tenant_context(tenant)
      return "" unless tenant.respond_to?(:name) && tenant.respond_to?(:id)
      return "" if tenant.name.blank? || tenant.id.blank?

      if WorkerMonitoring.configuration.log_context_formatter
        WorkerMonitoring.configuration.log_context_formatter.call(tenant)
      else
        " - #{tenant.name} (#{tenant.id})"
      end
    end
  end
end
