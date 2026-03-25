---
name: cloudflare
description: Manage Cloudflare domains, DNS records, SSL settings, zone configuration, firewall rules, tunnels, Workers, R2, Pages, Access, load balancers, and more via the Cloudflare API. Use when the user asks to set up a domain, add/edit/delete DNS records, configure SSL, check zone settings, manage Cloudflare Tunnels, configure tunnel ingress routes, manage Workers, R2 buckets, Pages deployments, Access apps, WAF rules, IP blocks, certificates, load balancers, domain registration, or audit logs.
metadata: {"openclaw":{"primaryEnv":"CLOUDFLARE_API_TOKEN","requires":{"env":["CLOUDFLARE_API_TOKEN"],"bins":["curl","jq","openssl"]}}}
---

# Cloudflare

Manage Cloudflare zones, DNS, SSL, tunnels, Workers, R2, Pages, Access, security, and more via the bundled `scripts/cf.sh` bash script.

## Prerequisites

- `curl`, `jq`, and `openssl` must be available on the system
- Set `CLOUDFLARE_API_TOKEN` environment variable
- Set `CLOUDFLARE_ACCOUNT_ID` for all account-level operations (tunnels, Workers, R2, Pages, etc.)
- Set `CLOUDFLARE_EMAIL` + `CLOUDFLARE_GLOBAL_KEY` for token management (creating/revoking API tokens)

## CLI: `scripts/cf.sh`

All operations go through the bundled `scripts/cf.sh` bash script. No external downloads needed.

```bash
# Run from skill directory
./scripts/cf.sh <command> [args...]
# Or reference by absolute path
/path/to/skills/cloudflare-toolkit/scripts/cf.sh <command> [args...]
```

---

## Commands

### Zones

| Command | Args | Description |
|---------|------|-------------|
| `help` | | Show all commands |
| `verify` | | Verify API token is valid |
| `zones` | `[domain]` | List zones (optionally filter by domain name) |
| `zone-get` | `<zone_id>` | Get zone details |
| `zone-id` | `<domain>` | Get zone ID from domain name |

### DNS

| Command | Args | Description |
|---------|------|-------------|
| `dns-list` | `<zone_id> [type] [name]` | List DNS records |
| `dns-create` | `<zone_id> <type> <name> <content> [proxied] [ttl]` | Create DNS record |
| `dns-update` | `<zone_id> <record_id> <type> <name> <content> [proxied] [ttl]` | Update DNS record |
| `dns-delete` | `<zone_id> <record_id>` | Delete DNS record |
| `dns-export` | `<zone_id>` | Export all records as JSON |
| `dns-import` | `<zone_id> <file.json>` | Import records from JSON |

### SSL & Settings

| Command | Args | Description |
|---------|------|-------------|
| `settings-list` | `<zone_id>` | List all zone settings |
| `setting-get` | `<zone_id> <setting>` | Get specific setting |
| `setting-set` | `<zone_id> <setting> <value>` | Update a setting |
| `ssl-get` | `<zone_id>` | Get current SSL mode |
| `ssl-set` | `<zone_id> <mode>` | Set SSL mode (off/flexible/full/strict) |

### Cache & Page Rules

| Command | Args | Description |
|---------|------|-------------|
| `cache-purge` | `<zone_id> [url1 url2 ...]` | Purge specific URLs or everything |
| `pagerules-list` | `<zone_id>` | List page rules |

### Tunnels *(requires CLOUDFLARE_ACCOUNT_ID)*

| Command | Args | Description |
|---------|------|-------------|
| `tunnels-list` | | List Cloudflare Tunnels |
| `tunnel-get` | `<tunnel_id>` | Get tunnel details |
| `tunnel-create` | `<name>` | Create a tunnel (generates secret) |
| `tunnel-delete` | `<tunnel_id>` | Delete a tunnel |
| `tunnel-config-get` | `<tunnel_id>` | Get tunnel ingress configuration |
| `tunnel-config-set` | `<tunnel_id> <json_file>` | Set tunnel ingress config from file |
| `tunnel-route-add` | `<tunnel_id> <hostname> <service> [path]` | Add a route to tunnel ingress config |
| `tunnel-route-remove` | `<tunnel_id> <hostname>` | Remove a route from tunnel ingress config |
| `tunnel-connections` | `<tunnel_id>` | List active tunnel connections |
| `tunnel-token` | `<tunnel_id>` | Get tunnel run token |

### Workers *(requires CLOUDFLARE_ACCOUNT_ID)*

| Command | Args | Description |
|---------|------|-------------|
| `workers-list` | | List Worker scripts |
| `worker-get` | `<name>` | Get Worker script details |
| `worker-routes` | `<zone_id>` | List Worker routes for a zone |
| `worker-route-create` | `<zone_id> <pattern> <script>` | Create a Worker route |

### Access / Zero Trust *(requires CLOUDFLARE_ACCOUNT_ID)*

| Command | Args | Description |
|---------|------|-------------|
| `access-apps` | `[zone_id]` | List Access applications (account if no zone given) |
| `access-policies` | `<app_id>` | List policies for an Access app |
| `access-policy-detail` | `<app_id> <policy_id>` | Get full policy details (include/exclude/require rules) |
| `access-app-create` | `<domain> <name> [session_duration]` | Create a self-hosted Access app (default: 24h) |
| `access-policy-create` | `<app_id> <name> <decision> <include_json>` | Create an Access policy with include rules |
| `access-policy-clone` | `<src_app_id> <target_app_id>` | Clone all policies from one app to another |

### WAF / Security

| Command | Args | Description |
|---------|------|-------------|
| `waf-rules` | `<zone_id>` | List WAF managed rule packages |
| `waf-overrides` | `<zone_id>` | List WAF overrides |
| `firewall-list` | `<zone_id>` | List firewall rules |
| `firewall-create` | `<zone_id> <expression> <action> [description]` | Create a firewall rule |
| `firewall-delete` | `<zone_id> <rule_id>` | Delete a firewall rule |
| `rate-limits` | `<zone_id>` | List rate limiting rules |
| `ip-list` | | List IP access rules (account level) |
| `ip-block` | `<ip> [note]` | Block an IP at account level |
| `ip-allow` | `<ip> [note]` | Allow an IP at account level |

### Redirect Rules

| Command | Args | Description |
|---------|------|-------------|
| `redirects-list` | `<zone_id>` | List redirect rules |
| `redirect-create` | `<zone_id> <source> <target> [status_code]` | Create redirect rule (default 301) |

### R2 Storage *(requires CLOUDFLARE_ACCOUNT_ID)*

| Command | Args | Description |
|---------|------|-------------|
| `r2-buckets` | | List R2 buckets |
| `r2-bucket-create` | `<name>` | Create an R2 bucket |
| `r2-bucket-delete` | `<name>` | Delete an R2 bucket |

### Pages *(requires CLOUDFLARE_ACCOUNT_ID)*

| Command | Args | Description |
|---------|------|-------------|
| `pages-list` | | List Pages projects |
| `pages-get` | `<name>` | Get Pages project details |
| `pages-deployments` | `<name>` | List deployments for a Pages project |

### Certificates

| Command | Args | Description |
|---------|------|-------------|
| `certs-list` | `<zone_id>` | List SSL certificate packs |
| `origin-certs` | | List origin CA certificates (account level) |

### Load Balancing *(requires CLOUDFLARE_ACCOUNT_ID)*

| Command | Args | Description |
|---------|------|-------------|
| `lb-pools` | | List load balancer pools |
| `lb-monitors` | | List load balancer monitors |

### Domain Registration *(requires CLOUDFLARE_ACCOUNT_ID)*

| Command | Args | Description |
|---------|------|-------------|
| `registrar-domains` | | List registered domains |
| `registrar-domain-get` | `<domain>` | Get domain registration details |

### Audit Log *(requires CLOUDFLARE_ACCOUNT_ID)*

| Command | Args | Description |
|---------|------|-------------|
| `audit-log` | `[hours]` | Recent audit events (default: 24h) |

### Token Management *(requires CLOUDFLARE_EMAIL + CLOUDFLARE_GLOBAL_KEY)*

| Command | Args | Description |
|---------|------|-------------|
| `token-create` | `<name> <presets\|perms> [zone_id]` | Create a scoped API token |
| `token-list` | | List all API tokens |
| `token-verify` | `<token_value>` | Verify a token is valid and active |
| `token-revoke` | `<token_id>` | Revoke/delete a token |
| `token-presets` | | Show available presets and individual permissions |

**Presets** for `token-create` (combine with commas):

| Preset | Permissions |
|--------|-------------|
| `dns` | DNS Write, Zone Read |
| `tunnels` | Tunnel Write |
| `access` | Access Apps Write, Access Policies Write |
| `security` | Firewall Write |
| `r2` | R2 Storage Write |
| `workers` | Workers Write |
| `pages` | Pages Write |
| `readonly` | Read-only across DNS, zones, tunnels, access, firewall, audit |
| `full` | Everything (write access to all services) |
| `infra` | DNS + Tunnels + Access (common for adding subdomains) |

**Examples:**
```bash
cf token-create "Dev Team" infra ZONE_ID_HERE
cf token-create "CI Pipeline" dns,tunnels
cf token-create "Read Only Audit" readonly
```

### Analytics

| Command | Args | Description |
|---------|------|-------------|
| `analytics` | `<zone_id> [since_minutes]` | Zone analytics (default: last 24h) |

---

## Required Token Permissions

When creating a Cloudflare API token, grant permissions per the features you need:

| Category | Required Permissions |
|----------|---------------------|
| Zones (read) | `Zone:Read` |
| DNS | `DNS:Edit` (or `DNS:Read` for list/export) |
| SSL / Settings | `Zone Settings:Edit` |
| Cache | `Cache Purge:Purge` |
| Page Rules | `Zone:Read`, `Page Rules:Edit` |
| Tunnels | `Account:Cloudflare Tunnel:Edit` |
| Workers | `Account:Workers Scripts:Edit`, `Zone:Workers Routes:Edit` |
| Access / Zero Trust | `Account:Access: Apps and Policies:Edit` |
| WAF / Firewall | `Zone:Firewall Services:Edit` |
| Rate Limits | `Zone:Zone WAF:Edit` |
| IP Access Rules | `Account:Account Firewall Access Rules:Edit` |
| Redirect Rules | `Zone:Config Rules:Edit` |
| R2 Storage | `Account:Workers R2 Storage:Edit` |
| Pages | `Account:Cloudflare Pages:Edit` |
| Certificates | `Zone:SSL and Certificates:Edit` |
| Origin CA Certs | `Account:Origin CA Key:Read` |
| Load Balancing | `Account:Load Balancers:Edit` |
| Domain Registration | `Account:Registrar:Edit` |
| Audit Log | `Account:Account Settings:Read` |

> **Tip:** For a single powerful token covering everything, use "Edit" on all Zone and Account resources. For production, scope tokens narrowly.

---

## Proxied flag

- `true` — orange cloud, traffic through Cloudflare (CDN, WAF, DDoS)
- `false` — grey cloud, DNS-only (use for MX, non-HTTP services)

## TTL

- `1` = automatic (Cloudflare-managed)
- Set explicit seconds for DNS-only records (e.g., `3600`)

---

## Typical workflows

### Point domain to server
```bash
cf zones example.com           # find zone ID
cf dns-create <zone_id> A example.com 1.2.3.4 true
cf dns-create <zone_id> CNAME www.example.com example.com true
```

### Set up a tunnel with ingress routes
```bash
cf tunnel-create my-tunnel                              # create
cf tunnel-route-add <id> app.example.com http://localhost:3000
cf tunnel-route-add <id> api.example.com http://localhost:8080
cf tunnel-config-get <id>                              # verify config
cf tunnel-token <id>                                   # get run token
```

### Block a bad IP
```bash
cf ip-block 1.2.3.4 "Scraper from incident #42"
```

### Enable strict SSL
```bash
cf ssl-set <zone_id> strict
```

### Check recent audit events
```bash
cf audit-log 48    # last 48 hours
```

---

## Safety rules

**Always confirm with the user before:**
- Deleting DNS records (`dns-delete`)
- Deleting tunnels (`tunnel-delete`)
- Changing SSL mode
- Creating or deleting firewall/WAF rules (`firewall-create`, `firewall-delete`)
- Blocking/allowing IPs (`ip-block`, `ip-allow`)
- Deleting R2 buckets (`r2-bucket-delete`)
- Any destructive operation

**Safe to do freely:**
- Listing/reading zones, records, settings, analytics
- Verifying token
- Viewing tunnel configs, connections, and tokens

## Reference

- **API guide** (record types, SSL modes, rate limits): `references/api-guide.md`
- **Examples** (full workflows for common tasks): `references/examples.md`
