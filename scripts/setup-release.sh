#!/bin/bash
# À lancer une seule fois, avec un compte admin du dépôt dans gh. Prépare la publication automatique :
#  - un environnement « release », accessible seulement depuis main ;
#  - une clé de déploiement, dont la partie privée n'existe que dans cet environnement ;
#  - les protections de main et des tags, que seuls les admins et cette clé contournent.
set -euo pipefail
REPO=eazyfresh-org/homebrew-jauge
API="repos/$REPO"
echo "Compte gh : $(gh api user --jq .login)"
[ "$(gh api "$API" --jq .permissions.admin)" = true ] || { echo "Ce compte n'est pas admin de $REPO : gh auth switch"; exit 1; }

TMP=$(mktemp -d); trap 'rm -rf "$TMP"' EXIT

echo "1/3 Environnement release, limité à main"
gh api -X PUT "$API/environments/release" --input - >/dev/null <<'JSON'
{"deployment_branch_policy":{"protected_branches":false,"custom_branch_policies":true}}
JSON
BRANCHES=$(gh api "$API/environments/release/deployment-branch-policies" --jq '[.branch_policies[].name] | join(" ")')
if [ "$BRANCHES" != main ]; then
  gh api -X POST "$API/environments/release/deployment-branch-policies" -f name=main -f type=branch >/dev/null
fi

echo "2/3 Clé de déploiement"
for id in $(gh api "$API/keys" --jq '.[] | select(.title == "Publication automatique") | .id'); do
  gh api -X DELETE "$API/keys/$id"
done
ssh-keygen -q -t ed25519 -N "" -C "publication-automatique" -f "$TMP/key"
gh api -X POST "$API/keys" -f title="Publication automatique" -f key="$(cat "$TMP/key.pub")" -F read_only=false >/dev/null
gh secret set RELEASE_KEY --repo "$REPO" --env release < "$TMP/key"

echo "3/3 Protections"
ruleset() {
  local id
  id=$(gh api "$API/rulesets" --jq ".[] | select(.name == \"$1\") | .id" | head -n 1)
  if [ -n "$id" ]; then gh api -X PUT "$API/rulesets/$id" --input - >/dev/null
  else gh api -X POST "$API/rulesets" --input - >/dev/null; fi
}
BYPASS='[{"actor_id":5,"actor_type":"RepositoryRole","bypass_mode":"always"},{"actor_id":null,"actor_type":"DeployKey","bypass_mode":"always"}]'
ruleset "Protection de main" <<JSON
{"name":"Protection de main","target":"branch","enforcement":"active","bypass_actors":$BYPASS,
 "conditions":{"ref_name":{"include":["~DEFAULT_BRANCH"],"exclude":[]}},
 "rules":[{"type":"deletion"},{"type":"non_fast_forward"},
  {"type":"pull_request","parameters":{"required_approving_review_count":1,"dismiss_stale_reviews_on_push":true,"require_code_owner_review":false,"require_last_push_approval":true,"required_review_thread_resolution":false}},
  {"type":"required_status_checks","parameters":{"strict_required_status_checks_policy":false,"required_status_checks":[{"context":"build","integration_id":15368},{"context":"lint","integration_id":15368}]}}]}
JSON
ruleset "Protection des versions" <<JSON
{"name":"Protection des versions","target":"tag","enforcement":"active","bypass_actors":$BYPASS,
 "conditions":{"ref_name":{"include":["refs/tags/v*"],"exclude":[]}},
 "rules":[{"type":"creation"},{"type":"update"},{"type":"deletion"}]}
JSON
echo "C'est prêt."
