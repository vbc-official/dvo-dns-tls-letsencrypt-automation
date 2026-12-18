#!/usr/bin/env bash
set -euo pipefail

SKILL_ID="140"
SKILL_SLUG="dvo-dns-tls-letsencrypt-automation"
REPO_URL="https://github.com/vbc-official/dvo-dns-tls-letsencrypt-automation.git"
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

show_help() {
  cat <<EOF
Usage: bash scripts/quickstart.sh [--info | --inputs | --checklist | --template FILE | --validate FILE | --install DIR]
Skill: [${SKILL_ID}] ${SKILL_SLUG}
EOF
}

show_info() {
  printf 'Skill ID: %s\n' "${SKILL_ID}"
  printf 'Slug:     %s\n' "${SKILL_SLUG}"
  printf 'Repo:     %s\n' "${REPO_URL}"
}

show_inputs() {
  printf 'Required inputs for %s:\n' "${SKILL_SLUG}"
  printf '  - %s: %s\n' "Domains & Wildcards" "Exact FQDNs and whether wildcard (*.domain.com) certs are required."
  printf '  - %s: %s\n' "DNS Provider & API" "Cloudflare, Route53, Cloud DNS, or ACME-DNS with scoped API token/IAM role."
  printf '  - %s: %s\n' "Runtime Environment" "Kubernetes (cert-manager + ExternalDNS) or Linux VM (Certbot / acme.sh / Caddy)."
  printf '  - %s: %s\n' "Renewal & Alerting Target" "Renewal lead time (default 30 days before expiry) and expiry alert threshold (14 days)."
}

show_checklist() {
  printf 'Verification checklist for %s:\n' "${SKILL_SLUG}"
  printf '%s\n' "1. [ ] Staging-tested and production-issued ACME Certificate / ClusterIssuer config"
  printf '%s\n' "2. [ ] Least-privilege DNS API token/IAM role for DNS-01 or ExternalDNS"
  printf '%s\n' "3. [ ] Automated post-renewal service reload hook verified"
  printf '%s\n' "4. [ ] External certificate expiry monitoring alert (< 14 days remaining)"
}

MODE="${1:---info}"
case "${MODE}" in
  --help|-h) show_help ;;
  --info) show_info ;;
  --inputs) show_inputs ;;
  --checklist) show_checklist ;;
  --template)
    OUT_FILE="${2:-input-template.json}"
    if command -v python >/dev/null 2>&1; then python "${SCRIPT_DIR}/run_skill.py" --template "${OUT_FILE}"; else node "${SCRIPT_DIR}/validate_skill.js" --template "${OUT_FILE}"; fi
    ;;
  --validate)
    IN_FILE="${2:?Missing input JSON file path}"
    if command -v python >/dev/null 2>&1; then python "${SCRIPT_DIR}/run_skill.py" --validate "${IN_FILE}"; else node "${SCRIPT_DIR}/validate_skill.js" --validate "${IN_FILE}"; fi
    ;;
  --install)
    TARGET_DIR="${2:-.agents/skills/${SKILL_SLUG}}"
    git clone "${REPO_URL}" "${TARGET_DIR}"
    ;;
  *)
    show_help
    exit 1
    ;;
esac
