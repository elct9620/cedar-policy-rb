use magnus::{value::Lazy, Error, ExceptionClass, Module, Ruby};

use crate::CEDAR_POLICY;

/// The base of every error Cedar raises, so one `rescue CedarPolicy::Error` catches them all.
pub static ERROR: Lazy<ExceptionClass> = Lazy::new(|ruby| {
    ruby.get_inner(&CEDAR_POLICY)
        .define_error("Error", ruby.exception_standard_error())
        .unwrap()
});

pub static PARSE_ERROR: Lazy<ExceptionClass> = Lazy::new(|ruby| {
    ruby.get_inner(&CEDAR_POLICY)
        .define_error("ParseError", ruby.get_inner(&ERROR))
        .unwrap()
});

pub static SCHEMA_ERROR: Lazy<ExceptionClass> = Lazy::new(|ruby| {
    ruby.get_inner(&CEDAR_POLICY)
        .define_error("SchemaError", ruby.get_inner(&ERROR))
        .unwrap()
});

pub static ENTITIES_ERROR: Lazy<ExceptionClass> = Lazy::new(|ruby| {
    ruby.get_inner(&CEDAR_POLICY)
        .define_error("EntitiesError", ruby.get_inner(&ERROR))
        .unwrap()
});

pub static CONTEXT_ERROR: Lazy<ExceptionClass> = Lazy::new(|ruby| {
    ruby.get_inner(&CEDAR_POLICY)
        .define_error("ContextError", ruby.get_inner(&ERROR))
        .unwrap()
});

pub static REQUEST_VALIDATION_ERROR: Lazy<ExceptionClass> = Lazy::new(|ruby| {
    ruby.get_inner(&CEDAR_POLICY)
        .define_error("RequestValidationError", ruby.get_inner(&ERROR))
        .unwrap()
});

pub static POLICY_SET_ERROR: Lazy<ExceptionClass> = Lazy::new(|ruby| {
    ruby.get_inner(&CEDAR_POLICY)
        .define_error("PolicySetError", ruby.get_inner(&ERROR))
        .unwrap()
});

pub fn init(ruby: &Ruby) -> Result<(), Error> {
    Lazy::force(&PARSE_ERROR, ruby);
    Lazy::force(&SCHEMA_ERROR, ruby);
    Lazy::force(&ENTITIES_ERROR, ruby);
    Lazy::force(&CONTEXT_ERROR, ruby);
    Lazy::force(&REQUEST_VALIDATION_ERROR, ruby);
    Lazy::force(&POLICY_SET_ERROR, ruby);

    Ok(())
}
