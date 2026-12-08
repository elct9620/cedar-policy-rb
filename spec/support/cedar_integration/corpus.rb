# frozen_string_literal: true

require "rubygems/package"
require "zlib"

module CedarIntegration
  # Test files inside the corpus tarball, read into memory: writing its tens of
  # thousands of small files to disk takes far longer than the tests themselves.
  class Corpus
    def initialize(tarball)
      @tarball = tarball
    end

    def files(pattern) = entries.keys.select { |path| File.fnmatch?(pattern, path) }
    def read(path) = entries.fetch(path)

    private

    def entries
      @entries ||= Zlib::GzipReader.open(@tarball) do |gzip|
        Gem::Package::TarReader.new(gzip).each.with_object({}) do |entry, entries|
          # A tar entry reads as binary; the files are UTF-8 text, as File.read returns them.
          entries[entry.full_name] = entry.read.force_encoding(Encoding::UTF_8) if entry.file?
        end
      end
    end
  end
end
