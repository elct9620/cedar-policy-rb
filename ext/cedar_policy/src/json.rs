use magnus::{value::ReprValue, Error, Module, RModule, Ruby, Value};

use crate::CEDAR_POLICY;

/// Writes a Ruby value as the JSON text Cedar parses, with the coder of
/// `CedarPolicy::JSONSerializable`: value objects give their Cedar form by `#as_json`,
/// and any other value without a JSON counterpart raises `JSON::GeneratorError`.
pub fn dump(ruby: &Ruby, value: Value) -> Result<String, Error> {
    let serializable: RModule = ruby
        .get_inner(&CEDAR_POLICY)
        .const_get("JSONSerializable")?;
    let coder: Value = serializable.const_get("CODER")?;
    coder.funcall("dump", (value,))
}
