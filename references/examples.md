# Cloudflare Toolkit — Examples

## Setup

```bash
export CLOUDFLARE_API_TOKEN="your-token"
export CLOUDFLARE_ACCOUNT_ID="your-account-id"
alias cf="bash /path/to/scripts/cf.sh"
```

## DNS Management

### Add a subdomain pointing to a server
```bash
ZONE=$(cf zone-id example.com)
cf dns-create $ZONE A app.example.com 203.0.113.10 true
```

### Add a CNAME for Vercel/Netlify
```bash
cf dns-create $ZONE CNAME shop.example.com cname.vercel-dns.com false
```

### Set up email (MX + SPF + DKIM)
```bash
cf dns-create $ZONE MX example.com "mx1.provider.com" false 1
cf dns-create $ZONE MX example.com "mx2.provider.com" false 5
cf dns-create $ZONE TXT example.com "v=spf1 include:_spf.provider.com ~all" false
cf dns-create $ZONE TXT mail._domainkey.example.com "v=DKIM1; k=rsa; p=..." false
```

### Backup and restore DNS
```bash
cf dns-export $ZONE > backup.json
cf dns-import $ZONE backup.json
```

---

## Cloudflare Tunnel — Full Setup

### Create a tunnel and add routes
```bash
# Create the tunnel
cf tunnel-create my-app-tunnel
# Note the tunnel ID from output

TUNNEL_ID="<tunnel-id-from-output>"

# Add routes (catch-all 404 is preserved automatically)
cf tunnel-route-add $TUNNEL_ID app.example.com http://localhost:3000
cf tunnel-route-add $TUNNEL_ID api.example.com http://localhost:8080
cf tunnel-route-add $TUNNEL_ID docs.example.com http://localhost:4000 /api

# Create DNS CNAMEs pointing to the tunnel
ZONE=$(cf zone-id example.com)
cf dns-create $ZONE CNAME app.example.com ${TUNNEL_ID}.cfargotunnel.com true
cf dns-create $ZONE CNAME api.example.com ${TUNNEL_ID}.cfargotunnel.com true

# Get the run token for cloudflared
cf tunnel-token $TUNNEL_ID
# Use: cloudflared tunnel --token <token> run
```

### View and modify tunnel config
```bash
cf tunnel-config-get $TUNNEL_ID          # see all ingress rules
cf tunnel-connections $TUNNEL_ID          # check active connections
cf tunnel-route-remove $TUNNEL_ID old.example.com  # remove a route
```

---

## Access / Zero Trust — Protect an App

### Create an Access app with Google SSO policy
```bash
# Create the Access application
cf access-app-create app.example.com "My App" 24h
# Note the app ID from output

APP_ID="<app-id-from-output>"

# Create a policy allowing specific email domains
cf access-policy-create $APP_ID "Team Access" allow \
  '[{"email_domain":{"domain":"mycompany.com"}},{"email_domain":{"domain":"partner.com"}}]'
```

### Clone policies from an existing app
```bash
# List existing apps to find the source
cf access-apps

# Clone all policies from source to target
cf access-policy-clone <source-app-id> <new-app-id>
```

### View policy details
```bash
cf access-policies $APP_ID
cf access-policy-detail $APP_ID <policy-id>
```

---

## Complete Workflow: New Subdomain with Tunnel + Access

This is the most common workflow — adding a new app behind an existing tunnel with SSO protection.

```bash
# Variables
ZONE=$(cf zone-id example.com)
TUNNEL_ID="existing-tunnel-id"
EXISTING_APP_ID="existing-access-app-id"

# 1. DNS — point subdomain at tunnel
cf dns-create $ZONE CNAME newapp.example.com ${TUNNEL_ID}.cfargotunnel.com true

# 2. Tunnel — route hostname to local port
cf tunnel-route-add $TUNNEL_ID newapp.example.com http://localhost:3462

# 3. Access — create app and clone existing policy
NEW_APP=$(cf access-app-create newapp.example.com "New App" 24h)
# Copy the app ID from output, then:
cf access-policy-clone $EXISTING_APP_ID <new-app-id>

# 4. Verify
cf dns-list $ZONE CNAME newapp.example.com
cf tunnel-config-get $TUNNEL_ID
cf access-apps
```

---

## Security

### Block a malicious IP
```bash
cf ip-block 198.51.100.42 "DDoS source - incident #123"
```

### Create a firewall rule
```bash
ZONE=$(cf zone-id example.com)
cf firewall-create $ZONE '(ip.src eq 198.51.100.0/24)' block "Block bad subnet"
```

### View rate limits and WAF rules
```bash
cf rate-limits $ZONE
cf waf-rules $ZONE
cf firewall-list $ZONE
```

---

## SSL

### Enable strict SSL (recommended)
```bash
cf ssl-set $ZONE strict
```

### View certificates
```bash
cf certs-list $ZONE
cf origin-certs
```

---

## R2 Storage

```bash
cf r2-buckets
cf r2-bucket-create my-assets
cf r2-bucket-delete old-bucket
```

---

## Pages

```bash
cf pages-list
cf pages-get my-project
cf pages-deployments my-project
```

---

## Monitoring & Debugging

### Zone analytics
```bash
cf analytics $ZONE          # last 24h
cf analytics $ZONE -60      # last 60 minutes
```

### Audit log
```bash
cf audit-log          # last 24h
cf audit-log 48       # last 48 hours
```

### Check tunnel health
```bash
cf tunnels-list                    # status: healthy/down
cf tunnel-connections $TUNNEL_ID   # active connectors
```

---

## Workers

```bash
cf workers-list
cf worker-get my-worker
cf worker-routes $ZONE
cf worker-route-create $ZONE "api.example.com/*" my-worker
```

---

## Domain Registration

```bash
cf registrar-domains
cf registrar-domain-get example.com
```
