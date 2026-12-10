use cedar_policy::{Decision, Response};
use magnus::{method, Error, Module, Ruby, Symbol};

use crate::{diagnostics::RDiagnostics, CEDAR_POLICY};

#[magnus::wrap(class = "CedarPolicy::Response")]
pub struct RResponse(Response);

impl RResponse {
    pub fn decision(ruby: &Ruby, rb_self: &Self) -> Symbol {
        match rb_self.0.decision() {
            Decision::Allow => ruby.to_symbol("allow"),
            Decision::Deny => ruby.to_symbol("deny"),
        }
    }

    fn is_allow(&self) -> bool {
        self.0.decision() == Decision::Allow
    }

    fn is_deny(&self) -> bool {
        self.0.decision() == Decision::Deny
    }

    pub fn diagnostics(&self) -> RDiagnostics {
        self.0.diagnostics().into()
    }
}

impl From<Response> for RResponse {
    fn from(response: Response) -> Self {
        RResponse(response)
    }
}

pub fn init(ruby: &Ruby) -> Result<(), Error> {
    let module = ruby.get_inner(&CEDAR_POLICY);
    let class = module.define_class("Response", ruby.class_object())?;
    class.define_method("decision", method!(RResponse::decision, 0))?;
    class.define_method("allow?", method!(RResponse::is_allow, 0))?;
    class.define_method("deny?", method!(RResponse::is_deny, 0))?;
    class.define_method("diagnostics", method!(RResponse::diagnostics, 0))?;

    Ok(())
}
