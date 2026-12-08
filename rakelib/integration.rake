# frozen_string_literal: true

namespace :integration do
  desc "Rewrite the failure list of cedar-integration-tests from the current results"
  task failure_list: :compile do
    $LOAD_PATH.unshift(File.expand_path("../lib", __dir__))
    require "cedar_policy"
    require_relative "../spec/support/cedar_integration"

    failures = CedarIntegration::Suite.new.flat_map(&:requests).reject(&:pass?).map(&:key)
    CedarIntegration::FailureList.load.update(failures).write
    puts "#{failures.size} failing requests in #{CedarIntegration::FAILURE_LIST}"
  end
end
