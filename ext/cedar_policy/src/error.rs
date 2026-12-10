use magnus::{value::Lazy, ExceptionClass, Module};

use crate::CEDAR_POLICY;

pub static PARSE_ERROR: Lazy<ExceptionClass> = Lazy::new(|ruby| {
    ruby.get_inner(&CEDAR_POLICY)
        .const_get("ParseError")
        .unwrap()
});

pub static SCHEMA_ERROR: Lazy<ExceptionClass> = Lazy::new(|ruby| {
    ruby.get_inner(&CEDAR_POLICY)
        .const_get("SchemaError")
        .unwrap()
});

pub static ENTITIES_ERROR: Lazy<ExceptionClass> = Lazy::new(|ruby| {
    ruby.get_inner(&CEDAR_POLICY)
        .const_get("EntitiesError")
        .unwrap()
});

pub static CONTEXT_ERROR: Lazy<ExceptionClass> = Lazy::new(|ruby| {
    ruby.get_inner(&CEDAR_POLICY)
        .const_get("ContextError")
        .unwrap()
});

pub static REQUEST_VALIDATION_ERROR: Lazy<ExceptionClass> = Lazy::new(|ruby| {
    ruby.get_inner(&CEDAR_POLICY)
        .const_get("RequestValidationError")
        .unwrap()
});

pub static POLICY_SET_ERROR: Lazy<ExceptionClass> = Lazy::new(|ruby| {
    ruby.get_inner(&CEDAR_POLICY)
        .const_get("PolicySetError")
        .unwrap()
});
