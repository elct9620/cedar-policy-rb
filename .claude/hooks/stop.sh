#!/usr/bin/env bash
#
# Stop hook: before a turn ends, confirm the extension still compiles, the specs
# pass against it and clippy reports nothing, so a broken state is fixed in the
# same turn instead of carried into the next one. Formatting is not gated here: the edit hook applies
# it as files are written, and the full `rake` gate runs on git push.
#
# stdin carries Claude Code's hook input JSON; decision:"block" hands the turn
# back to the model.

set -uo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"

input="$(cat)"

# The previous stop was already blocked by this hook; blocking again leaves no exit
if [ "$(printf '%s' "$input" | jq -r '.stop_hook_active // false')" = "true" ]; then
	exit 0
fi

cd "$ROOT" || exit 0

# A working tree matching HEAD has nothing new to verify
if git rev-parse --verify HEAD >/dev/null 2>&1 && [ -z "$(git status --porcelain)" ]; then
	exit 0
fi

report=""

record() {
	report="${report}## ${1}"$'\n'"$(printf '%s' "${2}" | tail -n 200)"$'\n\n'
}

# The specs load the compiled extension, so a failed compile makes them moot
if ! out="$(bundle exec rake compile 2>&1)"; then
	record "Compile (rake compile)" "$out"
elif ! out="$(bundle exec rspec 2>&1)"; then
	record "Specs (rspec)" "$out"
fi

if ! out="$(bundle exec rake clippy 2>&1)"; then
	record "Lint (rake clippy)" "$out"
fi

if [ -n "$report" ]; then
	jq -n --arg r "Quality gate failed before the turn ends; fix these first:"$'\n\n'"$report" \
		'{decision: "block", reason: $r}'
fi
