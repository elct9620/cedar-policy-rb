use cedar_policy::{
    ActionConstraint, EntityTypeName, EntityUid, PrincipalConstraint, ResourceConstraint,
    TemplatePrincipalConstraint, TemplateResourceConstraint,
};
use magnus::{value::ReprValue, Error, Module, RClass, Ruby, Value};

use crate::{entity_uid::to_euid_value, CEDAR_POLICY};

/// A principal or resource scope, read the same way for policies and templates;
/// a template leaves `entity` out where its scope holds a slot.
pub struct Scope {
    operator: &'static str,
    entity_type: Option<EntityTypeName>,
    entity: Option<EntityUid>,
}

impl Scope {
    fn new(
        operator: &'static str,
        entity_type: Option<EntityTypeName>,
        entity: Option<EntityUid>,
    ) -> Self {
        Self {
            operator,
            entity_type,
            entity,
        }
    }

    /// Builds the `Data` class named `class` in `CedarPolicy`.
    pub fn into_value(self, ruby: &Ruby, class: &str) -> Result<Value, Error> {
        let class: RClass = ruby.get_inner(&CEDAR_POLICY).const_get(class)?;

        // Data.new, not new_instance: Data#initialize takes keywords only
        class.funcall(
            "new",
            (
                ruby.to_symbol(self.operator),
                self.entity_type.map(|type_name| type_name.to_string()),
                self.entity.as_ref().map(to_euid_value),
            ),
        )
    }
}

impl From<PrincipalConstraint> for Scope {
    fn from(constraint: PrincipalConstraint) -> Self {
        match constraint {
            PrincipalConstraint::Any => Self::new("any", None, None),
            PrincipalConstraint::Eq(uid) => Self::new("eq", None, Some(uid)),
            PrincipalConstraint::In(uid) => Self::new("in", None, Some(uid)),
            PrincipalConstraint::Is(type_name) => Self::new("is", Some(type_name), None),
            PrincipalConstraint::IsIn(type_name, uid) => {
                Self::new("is_in", Some(type_name), Some(uid))
            }
        }
    }
}

impl From<ResourceConstraint> for Scope {
    fn from(constraint: ResourceConstraint) -> Self {
        match constraint {
            ResourceConstraint::Any => Self::new("any", None, None),
            ResourceConstraint::Eq(uid) => Self::new("eq", None, Some(uid)),
            ResourceConstraint::In(uid) => Self::new("in", None, Some(uid)),
            ResourceConstraint::Is(type_name) => Self::new("is", Some(type_name), None),
            ResourceConstraint::IsIn(type_name, uid) => {
                Self::new("is_in", Some(type_name), Some(uid))
            }
        }
    }
}

impl From<TemplatePrincipalConstraint> for Scope {
    fn from(constraint: TemplatePrincipalConstraint) -> Self {
        match constraint {
            TemplatePrincipalConstraint::Any => Self::new("any", None, None),
            TemplatePrincipalConstraint::Eq(uid) => Self::new("eq", None, uid),
            TemplatePrincipalConstraint::In(uid) => Self::new("in", None, uid),
            TemplatePrincipalConstraint::Is(type_name) => Self::new("is", Some(type_name), None),
            TemplatePrincipalConstraint::IsIn(type_name, uid) => {
                Self::new("is_in", Some(type_name), uid)
            }
        }
    }
}

impl From<TemplateResourceConstraint> for Scope {
    fn from(constraint: TemplateResourceConstraint) -> Self {
        match constraint {
            TemplateResourceConstraint::Any => Self::new("any", None, None),
            TemplateResourceConstraint::Eq(uid) => Self::new("eq", None, uid),
            TemplateResourceConstraint::In(uid) => Self::new("in", None, uid),
            TemplateResourceConstraint::Is(type_name) => Self::new("is", Some(type_name), None),
            TemplateResourceConstraint::IsIn(type_name, uid) => {
                Self::new("is_in", Some(type_name), uid)
            }
        }
    }
}

/// Builds `CedarPolicy::ActionConstraint`; an action scope holds no slot, so
/// policies and templates share it.
pub fn action_value(ruby: &Ruby, constraint: ActionConstraint) -> Result<Value, Error> {
    let (operator, entities) = match constraint {
        ActionConstraint::Any => ("any", Vec::new()),
        ActionConstraint::Eq(uid) => ("eq", vec![uid]),
        ActionConstraint::In(uids) => ("in", uids),
    };
    let class: RClass = ruby
        .get_inner(&CEDAR_POLICY)
        .const_get("ActionConstraint")?;

    class.funcall(
        "new",
        (
            ruby.to_symbol(operator),
            ruby.ary_from_iter(entities.iter().map(to_euid_value)),
        ),
    )
}
