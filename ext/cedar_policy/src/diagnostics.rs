use cedar_policy::{AuthorizationError, Diagnostics};
use magnus::{method, value::Lazy, Attr, Error, IntoValue, Module, RArray, RClass, Ruby, Value};

use crate::{utils::new_diagnostic, CEDAR_POLICY};

/// A policy that failed to evaluate; Cedar skips it and the authorization still completes.
static AUTHORIZATION_ERROR: Lazy<RClass> = Lazy::new(|ruby| {
    ruby.get_inner(&CEDAR_POLICY)
        .define_class("AuthorizationError", ruby.class_object())
        .unwrap()
});

#[magnus::wrap(class = "CedarPolicy::Diagnostics")]
pub struct RDiagnostics(Diagnostics);

impl RDiagnostics {
    fn reason(&self) -> Vec<String> {
        self.0.reason().map(|r| r.to_string()).collect()
    }

    fn errors(ruby: &Ruby, rb_self: &Self) -> RArray {
        ruby.ary_from_iter(rb_self.0.errors().map(AuthorizationErrorWrapper))
    }
}

impl From<&Diagnostics> for RDiagnostics {
    fn from(diagnostics: &Diagnostics) -> Self {
        RDiagnostics(diagnostics.clone())
    }
}

struct AuthorizationErrorWrapper<'a>(&'a AuthorizationError);

impl IntoValue for AuthorizationErrorWrapper<'_> {
    fn into_value_with(self, handle: &Ruby) -> Value {
        let policy_id = match self.0 {
            AuthorizationError::PolicyEvaluationError(e) => e.policy_id().to_string(),
        };
        new_diagnostic(
            handle,
            handle.get_inner(&AUTHORIZATION_ERROR),
            &[("@policy_id", policy_id), ("@message", self.0.to_string())],
        )
    }
}

pub fn init(ruby: &Ruby) -> Result<(), Error> {
    let module = ruby.get_inner(&CEDAR_POLICY);
    let class = module.define_class("Diagnostics", ruby.class_object())?;
    class.define_method("reason", method!(RDiagnostics::reason, 0))?;
    class.define_method("errors", method!(RDiagnostics::errors, 0))?;

    let error = ruby.get_inner(&AUTHORIZATION_ERROR);
    error.define_attr("policy_id", Attr::Read)?;
    error.define_attr("message", Attr::Read)?;

    Ok(())
}
