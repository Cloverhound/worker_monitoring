# frozen_string_literal: true

require "rails/railtie"

module WorkerMonitoring
  class Railtie < Rails::Railtie
    railtie_name :worker_monitoring

    initializer "worker_monitoring.configure" do
      ActiveSupport.on_load(:active_record) do
        require "worker_monitoring/monitored_worker_run"
        require "worker_monitoring/monitored_worker"
      end
    end

    generators do
      require "worker_monitoring/generators/worker_monitoring/install_generator"
    end
  end
end
