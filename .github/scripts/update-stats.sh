#!/usr/bin/env bash
# Writes the owner's contribution count (last year) and the total stars of all
# their repositories, including those of the organization, into the README badges.
# Private repositories of the owner are counted only when STATS_TOKEN is set.
# The organization is always read with the built-in token: a fine-grained token
# covers one owner, and the organization may reject it.
set -euo pipefail

contributions=$(gh api graphql -f login="$LOGIN" -f query='query($login: String!) {
  user(login: $login) {
    contributionsCollection { contributionCalendar { totalContributions } }
  }
}' | jq -er '.data.user.contributionsCollection.contributionCalendar.totalContributions')

if [ -z "${STATS_TOKEN:-}" ]; then
  echo "::notice::STATS_TOKEN is not set, counting stars of public repositories only"
fi

# count_stars <login> <token>: prints "<repositories> <stars>"
count_stars() {
  GH_TOKEN="$2" gh api graphql --paginate --slurp -f login="$1" -f query='query($login: String!, $endCursor: String) {
    repositoryOwner(login: $login) {
      repositories(first: 100, after: $endCursor, ownerAffiliations: OWNER) {
        nodes { stargazerCount }
        pageInfo { hasNextPage endCursor }
      }
    }
  }' | jq -er '[.[].data.repositoryOwner.repositories.nodes[].stargazerCount] | "\(length) \(add // 0)"'
}

stars=0
for owner in "$LOGIN" $ORGS; do
  token="$GH_TOKEN"
  if [ "$owner" = "$LOGIN" ]; then token="${STATS_TOKEN:-$GH_TOKEN}"; fi
  counts=$(count_stars "$owner" "$token")
  read -r repos owner_stars <<<"$counts"
  echo "$owner: $repos repositories, $owner_stars stars"
  stars=$((stars + owner_stars))
done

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
