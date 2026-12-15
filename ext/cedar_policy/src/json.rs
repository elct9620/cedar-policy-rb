use magnus::{kwargs, value::ReprValue, Error, Module, RClass, RModule, Ruby, Value};

use crate::CEDAR_POLICY;

/// Writes a Ruby value as the JSON text Cedar parses, with the coder of
/// `CedarPolicy::JSONSerializable`: value objects give their Cedar form by `#as_json`,
/// and any other value without a JSON counterpart raises `JSON::GeneratorError`.
pub fn dump(ruby: &Ruby, value: Value) -> Result<String, Error> {
    let coder: Value = serializable(ruby)?.const_get("CODER")?;
    coder.funcall("dump", (value,))
}

/// Reads the JSON text Cedar writes as the Ruby values `#as_json` hands out, with no nesting
/// limit: Cedar's own depth limit already bounds what it wrote, and its JSON nests deeper than
/// the expression it stands for.
pub fn load(ruby: &Ruby, json: &str) -> Result<Value, Error> {
    let module: RModule = ruby.class_object().const_get("JSON")?;
    module.funcall("parse", (json, kwargs!("max_nesting" => false)))
}

/// Makes `class` a `CedarPolicy::JSONSerializable`, whose `#to_json` follows its `#as_json`.
pub fn include_serializable(ruby: &Ruby, class: RClass) -> Result<(), Error> {
    class.include_module(serializable(ruby)?)
}

fn serializable(ruby: &Ruby) -> Result<RModule, Error> {
    ruby.get_inner(&CEDAR_POLICY).const_get("JSONSerializable")
}
