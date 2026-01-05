# frozen_string_literal: true

require_relative "lib/worker_monitoring/version"

Gem::Specification.new do |spec|
  spec.name = "worker_monitoring"
  spec.version = WorkerMonitoring::VERSION
  spec.authors = ["Ed Umansky"]
  spec.email = ["eumansky@cloverhound.com"]

  spec.summary = "Sidekiq worker monitoring with execution tracking and analytics"
  spec.description = "A gem for monitoring Sidekiq worker executions with run tracking, " \
                     "success/failure metrics, metadata capture, and optional tenant scoping."
  spec.required_ruby_version = ">= 3.0.0"

  spec.metadata["allowed_push_host"] = "https://rubygems.pkg.github.com/Cloverhound"

  gemspec = File.basename(__FILE__)
  spec.files = IO.popen(%w[git ls-files -z], chdir: __dir__, err: IO::NULL) do |ls|
    ls.readlines("\x0", chomp: true).reject do |f|
      (f == gemspec) ||
        f.start_with?(*%w[bin/ test/ spec/ features/ .git appveyor Gemfile])
    end
  end
  spec.bindir = "exe"
  spec.executables = spec.files.grep(%r{\Aexe/}) { |f| File.basename(f) }
  spec.require_paths = ["lib"]

  spec.add_dependency "activerecord", ">= 7.0"
  spec.add_dependency "activesupport", ">= 7.0"
  spec.add_dependency "railties", ">= 7.0"
  spec.add_dependency "sidekiq", ">= 6.0"
end
