# Automated DNS Records, Let's Encrypt TLS, and Cert Renewal (Tự động hóa bản ghi DNS, chứng chỉ TLS Let's Encrypt và gia hạn)

> **Category / Danh mục:** Cloud, DevOps & Platform | **Repository:** `vbc-official/dvo-dns-tls-letsencrypt-automation` | **License:** MIT

- **EN:** Automates DNS record management and Let's Encrypt / ACME TLS certificate issuance and renewal using cert-manager, ExternalDNS, or Certbot with DNS-01 and HTTP-01.
- **VI:** **Tự động hóa bản ghi DNS, chứng chỉ TLS Let's Encrypt và gia hạn** - Tự động hóa quản lý bản ghi DNS cùng cấp phát và gia hạn chứng chỉ TLS Let's Encrypt/ACME bằng cert-manager, ExternalDNS hoặc Certbot qua DNS-01 và HTTP-01.

---

## 1. Overview & Core Capabilities / Tổng quan & Chức năng

This bilingual SEO skill equips AI agents and practitioners with a complete, repeatable execution workflow for **Automated DNS Records, Let's Encrypt TLS, and Cert Renewal** (**Tự động hóa bản ghi DNS, chứng chỉ TLS Let's Encrypt và gia hạn**):
1. **Input Schema Enforcement / Kiểm tra đầu vào:** Validates 4 required input fields before execution begins.
2. **Structured 5-Step Workflow / Quy trình 5 bước chuẩn:** Guides execution from discovery and standards checks through final deliverable generation.
3. **Guardrails & Quality Gate / Kiểm soát chất lượng:** Enforces domain rules, highlights common failure modes, and provides a 4-item verification checklist.

## 2. When to Use & Sample Prompts / Khi nào sử dụng & Câu lệnh mẫu

- Production outages occur due to expired TLS certificates or manual renewal mistakes.
- Issuing wildcard certificates (*.example.com) or internal TLS certs that require DNS-01 challenges.
- Automating Kubernetes Ingress/Gateway DNS records and TLS secrets without manual registrar edits.

**Sample Prompts (EN / VI):**
- *"Use `dvo-dns-tls-letsencrypt-automation` to execute Automated DNS Records, Let's Encrypt TLS, and Cert Renewal for my current project."*
- *"Áp dụng skill `dvo-dns-tls-letsencrypt-automation` (Tự động hóa bản ghi DNS, chứng chỉ TLS Let's Encrypt và gia hạn) cho dự án hiện tại và xuất checklist nghiệm thu."*
- *"Generate the required input template and verification checklist for Automated DNS Records, Let's Encrypt TLS, and Cert Renewal."*

## 3. Core Principles & Standards / Nguyên tắc & Tiêu chuẩn

- Always test new ACME configurations against the Let's Encrypt Staging endpoint first to avoid hitting production rate limits.
- Prefer DNS-01 challenges for wildcard certificates and private/internal endpoints; use HTTP-01 for simple public HTTP Ingresses.
- Monitor certificate expiry independently (e.g., Prometheus blackbox_exporter) as a backstop to automated renewal.

## 4. Required Inputs / Dữ liệu đầu vào

| Input Field | Requirement & Format |
| :--- | :--- |
| **Domains & Wildcards** | Exact FQDNs and whether wildcard (*.domain.com) certs are required. |
| **DNS Provider & API** | Cloudflare, Route53, Cloud DNS, or ACME-DNS with scoped API token/IAM role. |
| **Runtime Environment** | Kubernetes (cert-manager + ExternalDNS) or Linux VM (Certbot / acme.sh / Caddy). |
| **Renewal & Alerting Target** | Renewal lead time (default 30 days before expiry) and expiry alert threshold (14 days). |

**Sample JSON Payload (`input.json`):**
```json
{
  "Domains & Wildcards": "<Exact FQDNs and whether wildcard (*.domain.com) >",
  "DNS Provider & API": "<Cloudflare, Route53, Cloud DNS, or ACME-DNS with>",
  "Runtime Environment": "<Kubernetes (cert-manager + ExternalDNS) or Linux>",
  "Renewal & Alerting Target": "<Renewal lead time (default 30 days before expiry>"
}
```

## 5. Step-by-Step Workflow / Quy trình thực hiện từng bước

### Step 1: Configure Least-Privilege DNS API Credentials
  - Create a zone-scoped API token or IAM policy limited to TXT/A/AAAA/CNAME record edits on the target zone.
  - Store the credential in a Kubernetes Secret or restricted root-only file (chmod 600).

### Step 2: Test Issuance Against Let's Encrypt Staging
  - Create a Staging ClusterIssuer / Certbot --staging run and verify ACME challenge completion.
  - Confirm DNS propagation or HTTP-01 /.well-known/acme-challenge/ reachability.

### Step 3: Switch to Production ACME Issuer and Automate Reload
  - Apply the production ClusterIssuer (acme-v02.api.letsencrypt.org) and issue the production Certificate.
  - Configure deploy hooks (e.g., nginx -s reload or Envoy SDS) so renewed certs take effect without downtime.

### Step 4: Configure ExternalDNS (If Kubernetes)
  - Deploy ExternalDNS with --policy=upsert-only (safer than sync) and txt-owner-id to prevent overwriting unrelated DNS records.
  - Annotate Ingress/Gateway resources with target hostnames and TTLs.

### Step 5: Verify Chain, Renewal Timer, and Expiry Monitoring
  - Inspect the full certificate chain with openssl s_client -connect host:443 -servername host.
  - Verify systemd timer / cron / cert-manager renewal schedule and set a 14-day expiry alert.

## 6. Rules, Formulas & Guardrails / Quy tắc & Định mức kiểm soát

- Let's Encrypt production rate limit: 50 certificates per registered domain per week; 5 duplicate certs per week.
- Always set ExternalDNS --txt-owner-id unique per cluster so multiple clusters do not fight over DNS records.
- Renew at 2/3 of certificate lifetime (at 60 days for 90-day certs, i.e., 30 days remaining).

## 7. Common Pitfalls & Verification Checklist / Lỗi thường gặp & Checklist nghiệm thu

### Common Pitfalls to Avoid
- [!] Debugging broken ACME configs directly against the production Let's Encrypt endpoint and getting rate-limited for 7 days.
- [!] Using ExternalDNS with --policy=sync on a shared DNS zone, accidentally deleting manually managed MX or TXT records.
- [!] Renewing a cert on disk without reloading Nginx/HAProxy, leaving the expired cert cached in worker memory.

### Verification Checklist
- [ ] Staging-tested and production-issued ACME Certificate / ClusterIssuer config
- [ ] Least-privilege DNS API token/IAM role for DNS-01 or ExternalDNS
- [ ] Automated post-renewal service reload hook verified
- [ ] External certificate expiry monitoring alert (< 14 days remaining)

## 8. Installation & Repository Layout / Hướng dẫn Cài đặt & Cấu trúc Kho

### Quick Install / Cài đặt nhanh
```bash
git clone https://github.com/vbc-official/dvo-dns-tls-letsencrypt-automation.git
```

- **Antigravity Plugin:** Copy this repository into `%USERPROFILE%\.gemini\config\plugins\dvo-dns-tls-letsencrypt-automation` (Windows) or `~/.gemini/config/plugins/dvo-dns-tls-letsencrypt-automation` (macOS/Linux).
- **Standalone Skill (Antigravity / Claude Code / Codex / Cursor / Gemini CLI):** Copy `skills/dvo-dns-tls-letsencrypt-automation/` into `.agents/skills/dvo-dns-tls-letsencrypt-automation` or `.claude/skills/dvo-dns-tls-letsencrypt-automation`.

### Repository Layout / Cấu trúc tệp
```text
dvo-dns-tls-letsencrypt-automation/
├── SKILL.md                              # Bilingual EN/VI agent instruction specification
├── skills/dvo-dns-tls-letsencrypt-automation/SKILL.md         # Plugin-compatible skill path
├── plugin.json                           # Antigravity plugin manifest
├── README.md                             # Bilingual EN/VI user & SEO guide
└── assets/icon.svg
```

## License / Giấy phép

MIT License - Copyright (c) 2026 Vietnam Enterprise Community Development Co., Ltd. (VBC).
