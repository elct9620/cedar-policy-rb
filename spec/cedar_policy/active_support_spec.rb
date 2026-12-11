# frozen_string_literal: true

require "open3"

# Which of ActiveSupport and cedar_policy loads first is fixed for the whole process, so each
# order runs in a process of its own. How a Rails duration is written is in authorizer_spec.
RSpec.describe "cedar_policy/active_support" do
  def loaded_features(script)
    lib = File.expand_path("../../lib", __dir__)
    Open3.capture3(RbConfig.ruby, "-w", "-I", lib, "-e", "#{script}; print $LOADED_FEATURES.grep(/active_support/)")
  end

  context "when ActiveSupport is loaded first, as in a Rails application" do
    subject(:output) { loaded_features('require "active_support"; require "cedar_policy"') }

    it { expect(output[0]).to include("cedar_policy/active_support.rb") }
    it { expect(output[1]).not_to include("circular require") }
  end

  context "when the application does not use ActiveSupport" do
    subject(:output) { loaded_features('require "cedar_policy"') }

    it { expect(output[0]).to eq("[]") }
  end
end
