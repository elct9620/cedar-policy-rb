use cedar_policy::Schema;
use magnus::{function, Error, Module, Object, RModule, Ruby};

use crate::error::SCHEMA_ERROR;

#[magnus::wrap(class = "CedarPolicy::Schema")]
pub struct RSchema(Schema);

impl RSchema {
    // The warnings report shadowed names; they do not make the schema invalid.
    fn new(ruby: &Ruby, schema: String) -> Result<Self, Error> {
        Schema::from_cedarschema_str(&schema)
            .map(|(schema, _warnings)| Self(schema))
            .map_err(|e| Error::new(ruby.get_inner(&SCHEMA_ERROR), e.to_string()))
    }

    fn from_json(ruby: &Ruby, json: String) -> Result<Self, Error> {
        Schema::from_json_str(&json)
            .map(Self)
            .map_err(|e| Error::new(ruby.get_inner(&SCHEMA_ERROR), e.to_string()))
    }
}

impl<'a> From<&'a RSchema> for &'a Schema {
    fn from(schema: &'a RSchema) -> Self {
        &schema.0
    }
}

pub fn init(ruby: &Ruby, module: &RModule) -> Result<(), Error> {
    let class = module.define_class("Schema", ruby.class_object())?;
    class.define_singleton_method("new", function!(RSchema::new, 1))?;
    class.define_singleton_method("from_json", function!(RSchema::from_json, 1))?;

    Ok(())
}
