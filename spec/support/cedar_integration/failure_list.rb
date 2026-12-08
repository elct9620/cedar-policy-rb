# frozen_string_literal: true

require "yaml"

module CedarIntegration
  # Requests this binding cannot pass yet, grouped by the missing capability.
  class FailureList
    UNTRIAGED = "untriaged"
    HEADER = <<~YAML.freeze
      # Requests of cedar-integration-tests this binding cannot pass yet.
      # Each group names the missing capability; its requests run as pending.
      # Run `rake integration:failure_list` to drop requests that pass and to add
      # new failures to "#{UNTRIAGED}". Move each new failure to its cause.
    YAML

    def self.load
      new(File.exist?(FAILURE_LIST) ? YAML.safe_load_file(FAILURE_LIST) || {} : {})
    end

    def initialize(groups)
      @groups = groups
    end

    def reason_for(json_request)
      @reasons ||= @groups.each_value.with_object({}) do |group, reasons|
        pairs(group).each { |pair| reasons[pair] = group["reason"] }
      end
      @reasons[json_request.key]
    end

    # Keep only the listed requests that still fail; file the unlisted failures as untriaged.
    def update(failures)
      unlisted = failures.to_set
      @groups.each_value do |group|
        kept = pairs(group).select { |pair| failures.include?(pair) }
        group["requests"] = nest(kept)
        unlisted -= kept
      end
      file_untriaged(unlisted)
      @groups.reject! { |_, group| group["requests"].empty? }
      @reasons = nil
      self
    end

    def write
      File.write(FAILURE_LIST, HEADER + @groups.sort.to_h.to_yaml.delete_prefix("---\n"))
    end

    private

    def file_untriaged(failures)
      requests = nest(pairs(@groups[UNTRIAGED]) + failures.to_a)
      @groups[UNTRIAGED] = { "reason" => "Not triaged yet", "requests" => requests }
    end

    def pairs(group)
      return [] unless group

      group.fetch("requests", {}).flat_map do |file, descriptions|
        descriptions.map { |description| [file, description] }
      end
    end

    def nest(pairs)
      pairs.uniq.group_by(&:first).sort.to_h { |file, grouped| [file, grouped.map(&:last)] }
    end
  end
end
