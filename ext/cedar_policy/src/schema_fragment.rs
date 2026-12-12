use cedar_policy::SchemaFragment;
use magnus::{function, Error, Module, Object, RModule, Ruby};

use crate::{error::SCHEMA_ERROR, stack::with_parser_stack};

#[magnus::wrap(class = "CedarPolicy::SchemaFragment")]
pub struct RSchemaFragment(SchemaFragment);

impl RSchemaFragment {
    fn new(ruby: &Ruby, schema: String) -> Result<Self, Error> {
        with_parser_stack(|| {
            SchemaFragment::from_cedarschema_str(&schema)
                .map(|(fragment, _)| fragment)
                .map_err(|e| e.to_string())
        })
        .map(Self)
        .map_err(|message| Error::new(ruby.get_inner(&SCHEMA_ERROR), message))
    }
}

impl From<&RSchemaFragment> for SchemaFragment {
    fn from(fragment: &RSchemaFragment) -> Self {
        fragment.0.clone()
    }
}

pub fn init(ruby: &Ruby, module: &RModule) -> Result<(), Error> {
    let class = module.define_class("SchemaFragment", ruby.class_object())?;
    class.define_singleton_method("new", function!(RSchemaFragment::new, 1))?;

    Ok(())
}
