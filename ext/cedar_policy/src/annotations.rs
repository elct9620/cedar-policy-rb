use std::collections::BTreeMap;

pub fn to_annotation_map<'a>(
    annotations: impl Iterator<Item = (&'a str, &'a str)>,
) -> BTreeMap<String, String> {
    annotations
        .map(|(key, value)| (key.to_string(), value.to_string()))
        .collect()
}
