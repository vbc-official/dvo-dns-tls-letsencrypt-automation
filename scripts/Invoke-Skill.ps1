<#
.SYNOPSIS
PowerShell runner for standalone skill repository dvo-dns-tls-letsencrypt-automation.
#>
[CmdletBinding()]
param(
    [ValidateSet('Info', 'Checklist', 'Template', 'Validate', 'InstallLocal', 'Playbook')]
    [string]$Mode = 'Info',
    [string]$Path = '',
    [string]$TargetDir = '.agents/skills/dvo-dns-tls-letsencrypt-automation'
)

$ErrorActionPreference = 'Stop'
$SkillId = '140'
$SkillSlug = 'dvo-dns-tls-letsencrypt-automation'
$RepoUrl = 'https://github.com/vbc-official/dvo-dns-tls-letsencrypt-automation.git'

$RequiredInputs = @(
    @{ Field = 'Domains & Wildcards'; Detail = 'Exact FQDNs and whether wildcard (*.domain.com) certs are required.' },
    @{ Field = 'DNS Provider & API'; Detail = 'Cloudflare, Route53, Cloud DNS, or ACME-DNS with scoped API token/IAM role.' },
    @{ Field = 'Runtime Environment'; Detail = 'Kubernetes (cert-manager + ExternalDNS) or Linux VM (Certbot / acme.sh / Caddy).' },
    @{ Field = 'Renewal & Alerting Target'; Detail = 'Renewal lead time (default 30 days before expiry) and expiry alert threshold (14 days).' }
)
$Checklist = @(
    'Staging-tested and production-issued ACME Certificate / ClusterIssuer config',
    'Least-privilege DNS API token/IAM role for DNS-01 or ExternalDNS',
    'Automated post-renewal service reload hook verified',
    'External certificate expiry monitoring alert (< 14 days remaining)'
)

$WorkflowSteps = @(
    @{ Step = 'Configure Least-Privilege DNS API Credentials'; Actions = @('Create a zone-scoped API token or IAM policy limited to TXT/A/AAAA/CNAME record edits on the target zone.', 'Store the credential in a Kubernetes Secret or restricted root-only file (chmod 600).') },
    @{ Step = 'Test Issuance Against Let''s Encrypt Staging'; Actions = @('Create a Staging ClusterIssuer / Certbot --staging run and verify ACME challenge completion.', 'Confirm DNS propagation or HTTP-01 /.well-known/acme-challenge/ reachability.') },
    @{ Step = 'Switch to Production ACME Issuer and Automate Reload'; Actions = @('Apply the production ClusterIssuer (acme-v02.api.letsencrypt.org) and issue the production Certificate.', 'Configure deploy hooks (e.g., nginx -s reload or Envoy SDS) so renewed certs take effect without downtime.') },
    @{ Step = 'Configure ExternalDNS (If Kubernetes)'; Actions = @('Deploy ExternalDNS with --policy=upsert-only (safer than sync) and txt-owner-id to prevent overwriting unrelated DNS records.', 'Annotate Ingress/Gateway resources with target hostnames and TTLs.') },
    @{ Step = 'Verify Chain, Renewal Timer, and Expiry Monitoring'; Actions = @('Inspect the full certificate chain with openssl s_client -connect host:443 -servername host.', 'Verify systemd timer / cron / cert-manager renewal schedule and set a 14-day expiry alert.') }
)
$Rules = @(
    'Let''s Encrypt production rate limit: 50 certificates per registered domain per week; 5 duplicate certs per week.',
    'Always set ExternalDNS --txt-owner-id unique per cluster so multiple clusters do not fight over DNS records.',
    'Renew at 2/3 of certificate lifetime (at 60 days for 90-day certs, i.e., 30 days remaining).'
)

switch ($Mode) {
    'Info' {
        [PSCustomObject]@{
            Id = $SkillId
            Slug = $SkillSlug
            Title = 'Automated DNS Records, Let''s Encrypt TLS, and Cert Renewal'
            Category = 'Cloud, DevOps & Platform'
            RequiredInputs = $RequiredInputs.Count
            ChecklistItems = $Checklist.Count
            CloneCommand = "git clone $RepoUrl $TargetDir"
        } | Format-List
    }
    'Checklist' {
        for ($i = 0; $i -lt $Checklist.Count; $i++) {
            Write-Output ("{0}. [ ] {1}" -f ($i + 1), $Checklist[$i])
        }
    }
    'Playbook' {
        Write-Output "Playbook for $SkillSlug ($SkillId)"
        for ($i = 0; $i -lt $WorkflowSteps.Count; $i++) {
            Write-Output ("{0}. {1}" -f ($i + 1), $WorkflowSteps[$i].Step)
            foreach ($act in $WorkflowSteps[$i].Actions) { Write-Output "   - $act" }
        }
        Write-Output "Rules:"
        foreach ($r in $Rules) { Write-Output "  * $r" }
    }
    'Template' {
        $outPath = if ($Path) { $Path } else { "$SkillSlug-input.json" }
        $tpl = [ordered]@{}
        foreach ($item in $RequiredInputs) { $tpl[$item.Field] = '' }
        $tpl | ConvertTo-Json -Depth 4 | Set-Content -Path $outPath -Encoding UTF8
        Write-Output "Created template at $outPath"
    }
    'Validate' {
        if (-not $Path -or -not (Test-Path $Path)) { throw "Provide an existing JSON file via -Path." }
        $payload = Get-Content -Path $Path -Raw -Encoding UTF8 | ConvertFrom-Json
        $missing = @()
        $present = @()
        foreach ($item in $RequiredInputs) {
            $f = $item.Field
            $val = $payload.$f
            if ($null -eq $val -or [string]::IsNullOrWhiteSpace([string]$val)) { $missing += $f } else { $present += $f }
        }
        [PSCustomObject]@{ Skill = $SkillSlug; Ready = ($missing.Count -eq 0); Present = $present; Missing = $missing } | ConvertTo-Json -Depth 4
        if ($missing.Count -gt 0) { exit 2 }
    }
    'InstallLocal' {
        git clone $RepoUrl $TargetDir
    }
}
