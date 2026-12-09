# frozen_string_literal: true

desc "Benchmark the read-only paths into Cedar; BENCH_LABEL names this build in the comparison"
task bench: :compile do
  ruby "-Ilib", "benchmark/authorize.rb"
end
