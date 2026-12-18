import fs from "node:fs";
import path from "node:path";

export interface SkillInputSpec {
  field: string;
  detail: string;
}

export interface WorkflowStepSpec {
  stepTitle: string;
  actions: string[];
}

export interface SkillSpecification {
  id: string;
  slug: string;
  title: string;
  description: string;
  category: string;
  language: string;
  inputsRequired: SkillInputSpec[];
  workflowSteps: WorkflowStepSpec[];
  rules: string[];
  pitfalls: string[];
  checklist: string[];
}

export interface ValidationSummary {
  slug: string;
  ready: boolean;
  readinessPercent: number;
  presentFields: string[];
  missingFields: string[];
}

export const SKILL_SPEC: SkillSpecification = {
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
};

export function createInputTemplate(): Record<string, string> {
  const template: Record<string, string> = {};
  for (const item of SKILL_SPEC.inputsRequired) {
    template[item.field] = "";
  }
  return template;
}

export function validateSkillInput(payload: Record<string, unknown>): ValidationSummary {
  const presentFields: string[] = [];
  const missingFields: string[] = [];
  for (const item of SKILL_SPEC.inputsRequired) {
    const raw = payload[item.field];
    const hasValue = raw !== undefined && raw !== null && String(raw).trim().length > 0;
    if (hasValue) presentFields.push(item.field);
    else missingFields.push(item.field);
  }
  const total = SKILL_SPEC.inputsRequired.length;
  const readinessPercent = total > 0 ? Math.round((presentFields.length / total) * 1000) / 10 : 100;
  return { slug: SKILL_SPEC.slug, ready: missingFields.length === 0, readinessPercent, presentFields, missingFields };
}

function runCli(): void {
  const args = process.argv.slice(2);
  if (args.includes("--checklist")) {
    console.log(SKILL_SPEC.checklist.map((item, idx) => `${idx + 1}. [ ] ${item}`).join("\n"));
    return;
  }
  const tplIdx = args.indexOf("--template");
  if (tplIdx !== -1 && args[tplIdx + 1]) {
    const outPath = path.resolve(args[tplIdx + 1]);
    fs.writeFileSync(outPath, JSON.stringify(createInputTemplate(), null, 2) + "\n", "utf8");
    console.log("Wrote template:", outPath);
    return;
  }
  const valIdx = args.indexOf("--validate");
  if (valIdx !== -1 && args[valIdx + 1]) {
    const parsed = JSON.parse(fs.readFileSync(path.resolve(args[valIdx + 1]), "utf8")) as Record<string, unknown>;
    const result = validateSkillInput(parsed);
    console.log(JSON.stringify(result, null, 2));
    if (!result.ready) process.exitCode = 2;
    return;
  }
  console.log(JSON.stringify({
    id: SKILL_SPEC.id,
    slug: SKILL_SPEC.slug,
    title: SKILL_SPEC.title,
    category: SKILL_SPEC.category,
    inputs: SKILL_SPEC.inputsRequired.map((x) => x.field),
  }, null, 2));
}

if (process.argv[1] && process.argv[1].endsWith("skill_runner.ts")) {
  runCli();
}
