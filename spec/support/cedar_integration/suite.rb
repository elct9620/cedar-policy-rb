# frozen_string_literal: true

module CedarIntegration
  # The test files of cedar-integration-tests, gathered from sources that answer
  # `files(pattern)` and `read(path)`: the handwritten tests and the generated corpus.
  class Suite
    include Enumerable

    def self.default_sources
      raise "#{SUITE} is empty; run `git submodule update --init`" unless File.exist?(File.join(SUITE, "README.md"))

      {
        Directory.new(SUITE) => "tests/**/*.json",
        Corpus.new(File.join(SUITE, "corpus-tests.tar.gz")) => "corpus-tests/*.json"
      }
    end

    def initialize(sources: self.class.default_sources)
      @sources = sources
    end

    # The suite also holds policy, schema and entities JSON; only files with "requests" are tests.
    def each
      return enum_for(:each) unless block_given?

      test_files.each do |source, file|
        json = JSON.parse(source.read(file))
        yield JsonTest.new(source, file, json) if json.is_a?(Hash) && json.key?("requests")
      end
    end

    private

    def test_files
      @sources.flat_map { |source, pattern| source.files(pattern).map { |file| [source, file] } }
              .reject { |_, file| file.end_with?(".entities.json") }
              .sort_by(&:last)
    end
  end
end
