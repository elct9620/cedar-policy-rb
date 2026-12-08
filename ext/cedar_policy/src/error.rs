use cedar_policy::AuthorizationError;
use magnus::{
    value::Lazy, Attr, Class, Error, ExceptionClass, IntoValue, Module, Object, RObject, Ruby,
    Value,
};

use crate::CEDAR_POLICY;

/// The base of every error Cedar reports, so one `rescue CedarPolicy::Error` catches them all.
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

pub static AUTHORIZATION_ERROR: Lazy<ExceptionClass> = Lazy::new(|ruby| {
    ruby.get_inner(&CEDAR_POLICY)
        .define_error("AuthorizationError", ruby.get_inner(&ERROR))
        .unwrap()
});

pub struct AuthorizationErrorWrapper(AuthorizationError);

impl From<AuthorizationError> for AuthorizationErrorWrapper {
    fn from(error: AuthorizationError) -> Self {
        AuthorizationErrorWrapper(error)
    }
}

impl IntoValue for AuthorizationErrorWrapper {
    fn into_value_with(self, handle: &Ruby) -> Value {
        let message = self.0.to_string();
        let policy_id = match self.0 {
            AuthorizationError::PolicyEvaluationError(e) => e.policy_id().to_string(),
        };
        let class = handle.get_inner(&AUTHORIZATION_ERROR);

        let error = class.new_instance((message,)).unwrap();
        let object = RObject::from_value(error.into_value_with(handle)).unwrap();
        object.ivar_set("@policy_id", policy_id).unwrap();
        error.into_value_with(handle)
    }
}

pub fn init(ruby: &Ruby) -> Result<(), Error> {
    Lazy::force(&PARSE_ERROR, ruby);
    Lazy::force(&ENTITIES_ERROR, ruby);
    Lazy::force(&CONTEXT_ERROR, ruby);
    Lazy::force(&REQUEST_VALIDATION_ERROR, ruby);

    let class = ruby.get_inner(&AUTHORIZATION_ERROR);
    class.define_attr("policy_id", Attr::Read)?;

    Ok(())
}
