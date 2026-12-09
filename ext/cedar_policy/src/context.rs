use crate::{error::CONTEXT_ERROR, json, stack::with_cedar_stack, CEDAR_POLICY};
use cedar_policy::{Context, EntityUid, Schema};
use magnus::{
    value::{Lazy, ReprValue},
    Error, Module, RClass, Ruby, TryConvert, Value,
};

static CONTEXT: Lazy<RClass> = Lazy::new(|ruby| {
    ruby.get_inner(&CEDAR_POLICY)
        .define_class("Context", ruby.class_object())
        .unwrap()
});

/// A Ruby context written as the JSON Cedar reads; `parse` turns it into a Cedar context.
pub struct ContextWrapper(String);

impl TryConvert for ContextWrapper {
    fn try_convert(value: Value) -> Result<Self, Error> {
        let handle = Ruby::get_with(value);
        match value.respond_to("to_hash", false) {
            Ok(true) => {
                let value: Value = value.funcall_public("to_hash", ())?;
                json::dump(&handle, value).map(Self)
            }
            Err(e) => Err(e),
            Ok(false) => Err(Error::new(
                handle.exception_arg_error(),
                format!("no implicit conversion of {} into Context", unsafe {
                    value.classname()
                }),
            )),
        }
    }
}

impl ContextWrapper {
    /// With a schema and the request's action, Cedar reads each attribute by the type the
    /// action declares for its context.
    pub fn parse(
        self,
        ruby: &Ruby,
        schema: Option<(&Schema, &EntityUid)>,
    ) -> Result<Context, Error> {
        with_cedar_stack(|| Context::from_json_str(&self.0, schema).map_err(|e| e.to_string()))
            .map_err(|message| Error::new(ruby.get_inner(&CONTEXT_ERROR), message))
    }
}

pub fn init(ruby: &Ruby) -> Result<(), Error> {
    Lazy::force(&CONTEXT, ruby);

    Ok(())
}
