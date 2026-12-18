---
name: dvo-dns-tls-letsencrypt-automation
description: >-
  Use when: Production outages occur due to expired TLS certificates or manual renewal mistakes. Automates DNS record management and Let's Encrypt / ACME TLS certificate issuance and renewal using cert-manager, ExternalDNS, or Certbot with DNS-01 and HTTP-01. Produces: Staging-tested and production-issued ACME Certificate / ClusterIssuer config. | Kích hoạt khi cần: Tự động hóa bản ghi DNS, chứng chỉ TLS Let's Encrypt và gia hạn - Tự động hóa quản lý bản ghi DNS cùng cấp phát và gia hạn chứng chỉ TLS Let's Encrypt/ACME bằng cert-manager, ExternalDNS hoặc Certbot qua DNS-01 và HTTP-01..
---

# Automated DNS Records, Let's Encrypt TLS, and Cert Renewal (Tự động hóa bản ghi DNS, chứng chỉ TLS Let's Encrypt và gia hạn)

> **Language Rule / Quy tắc ngôn ngữ:** Respond in the user's language (English or Vietnamese) or bilingually when requested.
> **Category / Danh mục:** Cloud, DevOps & Platform | **Repository:** `vbc-official/dvo-dns-tls-letsencrypt-automation`
> **VI Summary:** Tự động hóa quản lý bản ghi DNS cùng cấp phát và gia hạn chứng chỉ TLS Let's Encrypt/ACME bằng cert-manager, ExternalDNS hoặc Certbot qua DNS-01 và HTTP-01.

## 1. When to Use / Khi nào kích hoạt
- Production outages occur due to expired TLS certificates or manual renewal mistakes.
- Issuing wildcard certificates (*.example.com) or internal TLS certs that require DNS-01 challenges.
- Automating Kubernetes Ingress/Gateway DNS records and TLS secrets without manual registrar edits.

## 2. Core Principles & Standards / Nguyên tắc & Tiêu chuẩn
- Always test new ACME configurations against the Let's Encrypt Staging endpoint first to avoid hitting production rate limits.
- Prefer DNS-01 challenges for wildcard certificates and private/internal endpoints; use HTTP-01 for simple public HTTP Ingresses.
- Monitor certificate expiry independently (e.g., Prometheus blackbox_exporter) as a backstop to automated renewal.

## 3. Required Inputs / Dữ liệu đầu vào
| Input Field | Requirement & Format |
| :--- | :--- |
| **Domains & Wildcards** | Exact FQDNs and whether wildcard (*.domain.com) certs are required. |
| **DNS Provider & API** | Cloudflare, Route53, Cloud DNS, or ACME-DNS with scoped API token/IAM role. |
| **Runtime Environment** | Kubernetes (cert-manager + ExternalDNS) or Linux VM (Certbot / acme.sh / Caddy). |
| **Renewal & Alerting Target** | Renewal lead time (default 30 days before expiry) and expiry alert threshold (14 days). |

## 4. Step-by-Step Workflow / Quy trình thực hiện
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

## 5. Rules, Formulas & Guardrails / Quy tắc kiểm soát
- Let's Encrypt production rate limit: 50 certificates per registered domain per week; 5 duplicate certs per week.
- Always set ExternalDNS --txt-owner-id unique per cluster so multiple clusters do not fight over DNS records.
- Renew at 2/3 of certificate lifetime (at 60 days for 90-day certs, i.e., 30 days remaining).

## 6. Common Pitfalls & Verification Checklist / Lỗi thường gặp & Checklist nghiệm thu
### Common Pitfalls to Avoid
- [!] Debugging broken ACME configs directly against the production Let's Encrypt endpoint and getting rate-limited for 7 days.
- [!] Using ExternalDNS with --policy=sync on a shared DNS zone, accidentally deleting manually managed MX or TXT records.
- [!] Renewing a cert on disk without reloading Nginx/HAProxy, leaving the expired cert cached in worker memory.

### Verification Checklist
- [ ] Staging-tested and production-issued ACME Certificate / ClusterIssuer config
- [ ] Least-privilege DNS API token/IAM role for DNS-01 or ExternalDNS
- [ ] Automated post-renewal service reload hook verified
- [ ] External certificate expiry monitoring alert (< 14 days remaining)
