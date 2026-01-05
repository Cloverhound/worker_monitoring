# frozen_string_literal: true

require "rails/generators"
require "rails/generators/migration"

module WorkerMonitoring
  module Generators
    class InstallGenerator < Rails::Generators::Base
      include Rails::Generators::Migration

      source_root File.expand_path("templates", __dir__)

      class_option :tenant_class, type: :string, default: nil,
                   desc: "Name of the tenant model (e.g., Organization)"
      class_option :tenant_foreign_key, type: :string, default: "organization_id",
                   desc: "Foreign key column for tenant"

      def self.next_migration_number(dirname)
        next_migration_number = current_migration_number(dirname) + 1
        ActiveRecord::Migration.next_migration_number(next_migration_number)
      end

      def copy_migrations
        migration_template "create_monitored_workers.rb.tt",
                           "db/migrate/create_monitored_workers.rb"
        migration_template "create_monitored_worker_runs.rb.tt",
                           "db/migrate/create_monitored_worker_runs.rb"
      end

      def copy_initializer
        template "initializer.rb.tt", "config/initializers/worker_monitoring.rb"
      end

      def show_readme
        say ""
        say "Worker Monitoring installed successfully!", :green
        say ""
        say "Next steps:"
        say "  1. Review the migration files in db/migrate/"
        say "  2. Review config/initializers/worker_monitoring.rb"
        say "  3. Run: rails db:migrate"
        say ""
      end

      private

      def tenant_class
        options[:tenant_class]
      end

      def tenant_foreign_key
        options[:tenant_foreign_key]
      end

      def tenant_enabled?
        tenant_class.present?
      end
    end
  end
end
