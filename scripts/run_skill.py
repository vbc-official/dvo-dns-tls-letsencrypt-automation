#!/usr/bin/env python3
"""Python runner and input validator for dvo-dns-tls-letsencrypt-automation."""

import argparse
import json
import sys
from pathlib import Path
from typing import Any, Dict, List

SKILL_SPEC: Dict[str, Any] = json.loads(r"""{
  "id": "140",
  "slug": "dvo-dns-tls-letsencrypt-automation",
  "title": "Automated DNS Records, Let's Encrypt TLS, and Cert Renewal",
  "description": "Automates DNS record management and Let's Encrypt / ACME TLS certificate issuance and renewal using cert-manager, ExternalDNS, or Certbot with DNS-01 and HTTP-01.",
  "category": "Cloud, DevOps & Platform",
  "language": "en",
  "nd30Compliant": false,
  "inputsRequired": [
    {
      "field": "Domains & Wildcards",
      "detail": "Exact FQDNs and whether wildcard (*.domain.com) certs are required."
    },
    {
      "field": "DNS Provider & API",
      "detail": "Cloudflare, Route53, Cloud DNS, or ACME-DNS with scoped API token/IAM role."
    },
    {
      "field": "Runtime Environment",
      "detail": "Kubernetes (cert-manager + ExternalDNS) or Linux VM (Certbot / acme.sh / Caddy)."
    },
    {
      "field": "Renewal & Alerting Target",
      "detail": "Renewal lead time (default 30 days before expiry) and expiry alert threshold (14 days)."
    }
  ],
  "workflowSteps": [
    {
      "stepTitle": "Configure Least-Privilege DNS API Credentials",
      "actions": [
        "Create a zone-scoped API token or IAM policy limited to TXT/A/AAAA/CNAME record edits on the target zone.",
        "Store the credential in a Kubernetes Secret or restricted root-only file (chmod 600)."
      ]
    },
    {
      "stepTitle": "Test Issuance Against Let's Encrypt Staging",
      "actions": [
        "Create a Staging ClusterIssuer / Certbot --staging run and verify ACME challenge completion.",
        "Confirm DNS propagation or HTTP-01 /.well-known/acme-challenge/ reachability."
      ]
    },
    {
      "stepTitle": "Switch to Production ACME Issuer and Automate Reload",
      "actions": [
        "Apply the production ClusterIssuer (acme-v02.api.letsencrypt.org) and issue the production Certificate.",
        "Configure deploy hooks (e.g., nginx -s reload or Envoy SDS) so renewed certs take effect without downtime."
      ]
    },
    {
      "stepTitle": "Configure ExternalDNS (If Kubernetes)",
      "actions": [
        "Deploy ExternalDNS with --policy=upsert-only (safer than sync) and txt-owner-id to prevent overwriting unrelated DNS records.",
        "Annotate Ingress/Gateway resources with target hostnames and TTLs."
      ]
    },
    {
      "stepTitle": "Verify Chain, Renewal Timer, and Expiry Monitoring",
      "actions": [
        "Inspect the full certificate chain with openssl s_client -connect host:443 -servername host.",
        "Verify systemd timer / cron / cert-manager renewal schedule and set a 14-day expiry alert."
      ]
    }
  ],
  "rules": [
    "Let's Encrypt production rate limit: 50 certificates per registered domain per week; 5 duplicate certs per week.",
    "Always set ExternalDNS --txt-owner-id unique per cluster so multiple clusters do not fight over DNS records.",
    "Renew at 2/3 of certificate lifetime (at 60 days for 90-day certs, i.e., 30 days remaining)."
  ],
  "pitfalls": [
    "Debugging broken ACME configs directly against the production Let's Encrypt endpoint and getting rate-limited for 7 days.",
    "Using ExternalDNS with --policy=sync on a shared DNS zone, accidentally deleting manually managed MX or TXT records.",
    "Renewing a cert on disk without reloading Nginx/HAProxy, leaving the expired cert cached in worker memory."
  ],
  "checklist": [
    "Staging-tested and production-issued ACME Certificate / ClusterIssuer config",
    "Least-privilege DNS API token/IAM role for DNS-01 or ExternalDNS",
    "Automated post-renewal service reload hook verified",
    "External certificate expiry monitoring alert (< 14 days remaining)"
  ]
}""")


def build_template() -> Dict[str, str]:
    """Create starter JSON keyed by every required field."""
    return {item["field"]: "" for item in SKILL_SPEC["inputsRequired"]}


def validate_payload(payload: Dict[str, Any]) -> Dict[str, Any]:
    """Validate input JSON against required fields."""
    missing: List[str] = []
    present: List[str] = []
    for item in SKILL_SPEC["inputsRequired"]:
        field = item["field"]
        val = payload.get(field)
        if val is None or (isinstance(val, str) and not val.strip()):
            missing.append(field)
        else:
            present.append(field)
    total = len(SKILL_SPEC["inputsRequired"])
    score = round((len(present) / total) * 100, 1) if total else 100.0
    return {
        "skill": SKILL_SPEC["slug"],
        "ready": len(missing) == 0,
        "readinessPercent": score,
        "presentFields": present,
        "missingFields": missing,
    }


def render_runbook(payload: Dict[str, Any]) -> str:
    """Render structured Markdown runbook from supplied inputs."""
    lines = [
        f"# Runbook: [{SKILL_SPEC['id']}] {SKILL_SPEC['title']}",
        f"- Category: {SKILL_SPEC['category']}",
        "",
        "## Provided Inputs",
    ]
    for item in SKILL_SPEC["inputsRequired"]:
        field = item["field"]
        lines.append(f"- **{field}**: {payload.get(field, '<missing>')}")
    lines.append("")
    lines.append("## Workflow Steps")
    for idx, step in enumerate(SKILL_SPEC["workflowSteps"], start=1):
        lines.append(f"{idx}. **{step['stepTitle']}**")
        for act in step["actions"]:
            lines.append(f"   - {act}")
    lines.append("")
    lines.append("## Checklist")
    for chk in SKILL_SPEC["checklist"]:
        lines.append(f"- [ ] {chk}")
    return "\n".join(lines)


def main() -> int:
    parser = argparse.ArgumentParser(description=f"Runner for {SKILL_SPEC['slug']}")
    parser.add_argument("--info", action="store_true")
    parser.add_argument("--checklist", action="store_true")
    parser.add_argument("--template", metavar="FILE")
    parser.add_argument("--validate", metavar="FILE")
    parser.add_argument("--runbook", metavar="FILE")
    args = parser.parse_args()

    if args.template:
        out_path = Path(args.template)
        out_path.write_text(json.dumps(build_template(), indent=2, ensure_ascii=False) + "\n", encoding="utf-8")
        print(f"Wrote starter input template to {out_path}")
        return 0
    if args.validate:
        data = json.loads(Path(args.validate).read_text(encoding="utf-8"))
        report = validate_payload(data)
        print(json.dumps(report, indent=2, ensure_ascii=False))
        return 0 if report["ready"] else 2
    if args.runbook:
        data = json.loads(Path(args.runbook).read_text(encoding="utf-8"))
        print(render_runbook(data))
        return 0
    if args.checklist:
        for idx, chk in enumerate(SKILL_SPEC["checklist"], start=1):
            print(f"{idx}. [ ] {chk}")
        return 0

    print(json.dumps({
        "id": SKILL_SPEC["id"],
        "slug": SKILL_SPEC["slug"],
        "title": SKILL_SPEC["title"],
        "category": SKILL_SPEC["category"],
        "requiredInputCount": len(SKILL_SPEC["inputsRequired"]),
        "workflowStepCount": len(SKILL_SPEC["workflowSteps"]),
    }, indent=2, ensure_ascii=False))
    return 0


if __name__ == "__main__":
    sys.exit(main())
