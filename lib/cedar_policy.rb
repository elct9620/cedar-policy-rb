# frozen_string_literal: true

require "bigdecimal"
require "date"
require "ipaddr"
require "json"

require_relative "cedar_policy/version"
require_relative "cedar_policy/error"
require_relative "cedar_policy/json_serializable"
require_relative "cedar_policy/fresh_stack"
require_relative "cedar_policy/entity_uid"
require_relative "cedar_policy/duration"
require_relative "cedar_policy/entity"
require_relative "cedar_policy/entities"
require_relative "cedar_policy/context"
require_relative "cedar_policy/principal_constraint"
require_relative "cedar_policy/template_principal_constraint"
require_relative "cedar_policy/action_constraint"
require_relative "cedar_policy/resource_constraint"
require_relative "cedar_policy/template_resource_constraint"
require_relative "cedar_policy/authorization_error"
require_relative "cedar_policy/validation_error"
require_relative "cedar_policy/validation_warning"
require_relative "cedar_policy/schema_warning"

begin
  RUBY_VERSION =~ /(\d+\.\d+)/
  require "cedar_policy/#{Regexp.last_match(1)}/cedar_policy"
rescue LoadError
  require "cedar_policy/cedar_policy"
end

# ActiveSupport stays optional: its types join only when the application has loaded it
require_relative "cedar_policy/active_support" if defined?(ActiveSupport)
