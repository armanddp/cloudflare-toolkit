# Cloudflare Toolkit

An agent skill for managing Cloudflare infrastructure — DNS, tunnels, Workers, Access/Zero Trust, R2, Pages, certificates, and more — via a single bash script.

## Features

- **62 commands** across 12 categories
- Single `cf.sh` script — no dependencies beyond `curl` and `jq`
- Token management with presets (create scoped API tokens in one command)
- Tunnel ingress config management (add/remove routes)
- Access app creation with policy cloning
- Full DNS, SSL, WAF, R2, Pages, Workers, Load Balancing support

## Quick Start

```bash
export CLOUDFLARE_API_TOKEN="your-token"
export CLOUDFLARE_ACCOUNT_ID="your-account-id"

bash scripts/cf.sh zones          # list zones
bash scripts/cf.sh help           # see all commands
```

## As an Agent Skill

Install the `.skill` file in your agent (Claude Code, Codex, OpenClaw, etc.) and the agent will use `cf.sh` to manage your Cloudflare infrastructure.

## Commands

Run `cf help` for the full list. Categories:

- **Zones & DNS** — CRUD, export/import
- **Tunnels** — create, config, routes, connections, tokens
- **Access/Zero Trust** — apps, policies, cloning
- **Workers** — scripts, routes
- **WAF/Security** — firewall rules, IP block/allow, rate limits
- **R2 Storage** — bucket management
- **Pages** — projects, deployments
- **Certificates** — SSL, origin certs
- **Load Balancing** — pools, monitors
- **Domain Registration** — registrar domains
- **Audit Log** — recent events
- **Token Management** — create/list/verify/revoke with presets

## License

MIT
