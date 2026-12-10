# frozen_string_literal: true

RSpec.describe CedarPolicy do
  it "has a version number" do
    expect(CedarPolicy::VERSION).not_to be nil
  end

  describe ".with_fresh_stack" do
    let(:fresh?) { -> { described_class.send(:fresh_stack?) } }

    it { expect(described_class.with_fresh_stack { :done }).to eq(:done) }
    it { expect(described_class.with_fresh_stack { fresh?.call }).to be(true) }
    it { expect(described_class.with_fresh_stack { Fiber.new { fresh?.call }.resume }).to be(true) }
    it { expect(described_class.with_fresh_stack { Thread.new { fresh?.call }.value }).to be(true) }
    it { expect(fresh?.call).to be(false) }

    it "keeps a fresh stack when nested" do
      inner = -> { described_class.with_fresh_stack { nil } }
      expect(described_class.with_fresh_stack { inner.call.then { fresh?.call } }).to be(true)
    end

    it "ends when the block raises" do
      expect { described_class.with_fresh_stack { raise "failed" } }.to raise_error("failed")
      expect(fresh?.call).to be(false)
    end
  end
end
