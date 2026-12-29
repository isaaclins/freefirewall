#!/usr/bin/env bash
# Regression harness for #879.
#
# Suggest a Rule on a destination a rule already covers writes a message and
# stays on the tab. Only the Suggestions tab drew that message, so from Apps,
# No Name and New Since Update the click seemed to do nothing.
#
# Checked here, by the source, since no harness can drive the SwiftUI page:
#   - the notice cards, which every tab shows, draw the message, and it alone
#     is enough to show them
#   - the Suggestions tab doesn't draw it a second time
#   - a reload clears it like the other notices
#   - New Rule and Suggest a Rule each clear the other's message, so two green
#     cards never pile up
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
VIEW="$ROOT/Sources/GUI/Views/InsightsView.swift"

failures=0
fail() { printf 'covered message: FAIL: %s\n' "$1" >&2; failures=$((failures + 1)); }
pass() { printf 'covered message: PASS: %s\n' "$1"; }

# The member that starts on the line matching $1, up to its closing brace,
# without comment lines.
member() {
  awk -v start="$1" 'index($0, start) {inside=1} inside && !/^ *\/\// {print} inside && /^    }$/ {exit}' "$VIEW"
}

notices="$(member 'private var notices: some View')"
suggestions="$(member 'private var proposalsSection: some View')"
reload="$(member 'func reload() {')"
editor="$(member 'private func openRuleEditor(')"
[ -n "$notices" ] && [ -n "$suggestions" ] && [ -n "$reload" ] && [ -n "$editor" ] \
  || fail "could not find notices, proposalsSection, reload() or openRuleEditor() in InsightsView.swift"

card="$(grep -A1 '= model\.acceptMessage {' <<<"$notices" || true)"
if grep -q 'model\.acceptMessage != nil' <<<"$notices" && grep -q 'NoticeCard(' <<<"$card"; then
  pass "the notice cards on every tab show the message"
else
  fail "the notice cards leave the message out, so only one tab can show it"
fi

if grep -q 'acceptMessage' <<<"$suggestions"; then
  fail "the Suggestions tab draws the message a second time"
else
  pass "the Suggestions tab leaves the message to the notice cards"
fi

if grep -q 'acceptMessage = nil' <<<"$reload"; then
  pass "a reload clears the message"
else
  fail "a reload leaves the message on the page"
fi

if grep -q 'acceptMessage = nil' <<<"$editor"; then
  pass "New Rule clears the message"
else
  fail "New Rule leaves the message next to its own"
fi

covered="$(grep -c 'acceptMessage = String(localized: "A rule already covers' "$VIEW" || true)"
cleared="$(grep -B1 'acceptMessage = String(localized: "A rule already covers' "$VIEW" | grep -c 'ruleAddedMessage = nil' || true)"
if [ "$covered" -gt 0 ] && [ "$covered" = "$cleared" ]; then
  pass "Suggest a Rule clears New Rule's message"
else
  fail "Suggest a Rule leaves New Rule's message next to its own"
fi

if [ "$failures" -ne 0 ]; then
  printf 'covered message: %d failure(s)\n' "$failures" >&2
  exit 1
fi
echo "covered message: all checks passed"
