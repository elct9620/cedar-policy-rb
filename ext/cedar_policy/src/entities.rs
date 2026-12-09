use crate::{error::ENTITIES_ERROR, json, schema::RSchema, stack::with_cedar_stack, CEDAR_POLICY};
use cedar_policy::Entities;
use magnus::{
    value::{Lazy, ReprValue},
    Error, Module, RClass, Ruby, TryConvert, Value,
};

static ENTITIES: Lazy<RClass> = Lazy::new(|ruby| {
    ruby.get_inner(&CEDAR_POLICY)
        .define_class("Entities", ruby.class_object())
        .unwrap()
});

pub struct EntitiesWrapper(Entities);

impl From<EntitiesWrapper> for Entities {
    fn from(value: EntitiesWrapper) -> Self {
        value.0
    }
}

impl TryConvert for EntitiesWrapper {
    fn try_convert(value: Value) -> Result<Self, Error> {
        let handle = Ruby::get_with(value);
        match value.respond_to("to_ary", false) {
            Ok(true) => {
                let schema = schema_of(&handle, value)?;
                let value: Value = value.funcall_public("to_ary", ())?;
                let json = json::dump(&handle, value)?;
                let entities = with_cedar_stack(|| {
                    Entities::from_json_str(&json, schema.map(Into::into))
                        .map_err(|e| e.to_string())
                })
                .map_err(|message| Error::new(handle.get_inner(&ENTITIES_ERROR), message))?;
                Ok(Self(entities))
            }
            Err(e) => Err(e),
            Ok(false) => Err(Error::new(
                handle.exception_arg_error(),
                format!("no implicit conversion of {} into Entities", unsafe {
                    value.classname()
                }),
            )),
        }
    }
}

/// Only an `Entities` carries a schema; an Array of entities parses without one.
fn schema_of(ruby: &Ruby, value: Value) -> Result<Option<&'static RSchema>, Error> {
    if !value.is_kind_of(ruby.get_inner(&ENTITIES)) {
        return Ok(None);
    }

    TryConvert::try_convert(value.funcall_public::<_, _, Value>("schema", ())?)
}

pub fn init(ruby: &Ruby) -> Result<(), Error> {
    Lazy::force(&ENTITIES, ruby);
    Ok(())
}
