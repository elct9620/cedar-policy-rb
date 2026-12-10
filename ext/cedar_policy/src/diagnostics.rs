use cedar_policy::{AuthorizationError, Diagnostics};
use magnus::{method, value::Lazy, Error, IntoValue, Module, RArray, RClass, Ruby, Value};

use crate::{utils::new_diagnostic, CEDAR_POLICY};

static AUTHORIZATION_ERROR: Lazy<RClass> = Lazy::new(|ruby| {
    ruby.get_inner(&CEDAR_POLICY)
        .const_get("AuthorizationError")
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

    Ok(())
}
