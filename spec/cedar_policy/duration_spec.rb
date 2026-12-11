# frozen_string_literal: true

RSpec.describe CedarPolicy::Duration do
  subject(:duration) { CedarPolicy::Duration.new("1h30m") }

  describe ".new" do
    context "when Cedar cannot read the text" do
      subject(:duration) { CedarPolicy::Duration.new("1 hour") }

      it { expect { duration }.to raise_error(CedarPolicy::ParseError, /invalid duration pattern/) }
    end

    context "when the length overflows Cedar's milliseconds" do
      subject(:duration) { CedarPolicy::Duration.new("9223372036854775807d") }

      it { expect { duration }.to raise_error(CedarPolicy::ParseError, /overflows/) }
    end

    context "when called inside a Fiber" do
      subject(:duration) { Fiber.new { CedarPolicy::Duration.new("90m") }.resume }

      it { is_expected.to eq(CedarPolicy::Duration.new("1h30m")) }
    end
  end

  describe "#==" do
    it { is_expected.to eq(CedarPolicy::Duration.new("1h30m")) }
    it { is_expected.to eq(CedarPolicy::Duration.new("90m")) }
    it { is_expected.not_to eq(CedarPolicy::Duration.new("1h")) }
  end

  describe "#eql?" do
    it { is_expected.to be_eql(CedarPolicy::Duration.new("90m")) }
  end

  describe "#hash" do
    subject { duration.hash }

    it { is_expected.to eq(CedarPolicy::Duration.new("5400s").hash) }
  end

  describe "#to_s" do
    subject { duration.to_s }

    it { is_expected.to eq("1h30m") }
  end

  describe "#inspect" do
    subject { duration.inspect }

    it { is_expected.to eq('duration("1h30m")') }
  end

  describe "#to_json" do
    subject { JSON.parse(duration.to_json) }

    it { is_expected.to eq("__extn" => { "fn" => "duration", "arg" => "1h30m" }) }
  end
end
