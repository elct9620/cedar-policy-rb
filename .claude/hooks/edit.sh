#!/usr/bin/env bash
#
# PostToolUse hook: bring a file just written in line with the project's
# formatting and lint rules, so every later step builds on a file that already
# passes the checks `rake` runs in CI.
#
# Formatting is applied silently because it is not a decision; what the linter
# still reports is, so exit 2 hands stderr back to the model for correction.

set -uo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"

file="$(jq -r '.tool_response.filePath // .tool_input.file_path // empty')"
[ -n "$file" ] || exit 0
[ -f "$file" ] || exit 0

# A file outside the project does not answer to the project's rules
case "$file" in
"$ROOT"/*) ;;
*) exit 0 ;;
esac

cd "$ROOT" || exit 0

case "$file" in
*.rs)
	# rustfmt reads the crate's edition from Cargo.toml only through cargo;
	# a failure here is a file that no longer parses
	command -v cargo >/dev/null 2>&1 || exit 0
	if ! out="$(cargo fmt 2>&1)"; then
		printf 'rustfmt could not format the crate:\n%s\n' "$out" >&2
		exit 2
	fi
	;;
*.rb | *.rake | *.gemspec | */Gemfile | */Rakefile)
	# RuboCop answers only for the files .rubocop.yml includes; whatever its
	# autocorrection leaves behind is reported
	command -v bundle >/dev/null 2>&1 || exit 0
	if ! out="$(bundle exec rubocop -A --force-exclusion --only-recognized-file-types \
		--format simple "$file" 2>&1)"; then
		printf 'RuboCop still reports problems in %s:\n%s\n' "${file#"$ROOT"/}" "$out" >&2
		exit 2
	fi
	;;
esac

exit 0
