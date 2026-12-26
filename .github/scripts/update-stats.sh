#!/usr/bin/env bash
# Writes the owner's contribution count (last year) and the total stars of
# their public repositories into the README badges.
set -euo pipefail

query='query($login: String!, $endCursor: String) {
  user(login: $login) {
    contributionsCollection { contributionCalendar { totalContributions } }
    repositories(first: 100, after: $endCursor, ownerAffiliations: OWNER, privacy: PUBLIC, isFork: false) {
      nodes { stargazerCount }
      pageInfo { hasNextPage endCursor }
    }
  }
}'

pages=$(gh api graphql --paginate --slurp -f query="$query" -f login="$LOGIN")
contributions=$(jq -er '.[0].data.user.contributionsCollection.contributionCalendar.totalContributions' <<<"$pages")
stars=$(jq -er '[.[].data.user.repositories.nodes[].stargazerCount] | add // 0' <<<"$pages")

echo "Contributions: $contributions, stars: $stars"

# 1234567 -> 1%2C234%2C567 (a URL-encoded thousands separator)
group() { sed -E ':a; s/^([0-9]+)([0-9]{3})/\1%2C\2/; ta' <<<"$1"; }

set_badge() {
  if ! grep -q "badge/$1-[0-9%C]*-" README.md; then
    echo "Badge $1 not found in README.md" >&2
    exit 1
  fi
  sed -i -E "s|(badge/$1-)[0-9%C]+-|\1$(group "$2")-|" README.md
}

set_badge "Total%20Contributions" "$contributions"
set_badge "Stars" "$stars"
