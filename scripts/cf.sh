#!/usr/bin/env bash
# cf — Cloudflare API wrapper for OpenClaw
# Usage: cf <command> [args...]
#
# Requires: CLOUDFLARE_API_TOKEN environment variable
#           CLOUDFLARE_ACCOUNT_ID for account-level operations

set -euo pipefail

CF_API="https://api.cloudflare.com/client/v4"
TOKEN="${CLOUDFLARE_API_TOKEN:?Set CLOUDFLARE_API_TOKEN}"

# --- helpers ---

_curl() {
  curl -sS -H "Authorization: Bearer $TOKEN" -H "Content-Type: application/json" "$@"
}

_get()    { _curl "$CF_API$1"; }
_post()   { _curl -X POST -d "$2" "$CF_API$1"; }
_put()    { _curl -X PUT -d "$2" "$CF_API$1"; }
_patch()  { _curl -X PATCH -d "$2" "$CF_API$1"; }
_delete() { _curl -X DELETE "$CF_API$1"; }

_jq_check() {
  if ! command -v jq &>/dev/null; then
    cat  # passthrough raw JSON
  else
    jq "$@"
  fi
}

_require_acct() {
  echo "${CLOUDFLARE_ACCOUNT_ID:?Set CLOUDFLARE_ACCOUNT_ID for this operation}"
}

# --- zones ---

cmd_zones_list() {
  local args=""
  [[ "${1:-}" ]] && args="?name=$1"
  _get "/zones$args" | _jq_check '.result[] | {id, name, status, name_servers}'
}

cmd_zone_get() {
  local zone_id="${1:?Usage: cf zone-get <zone_id>}"
  _get "/zones/$zone_id" | _jq_check '.result | {id, name, status, name_servers, plan: .plan.name}'
}

cmd_zone_id() {
  local domain="${1:?Usage: cf zone-id <domain>}"
  _get "/zones?name=$domain" | _jq_check -r '.result[0].id // empty'
}

# --- DNS records ---

cmd_dns_list() {
  local zone_id="${1:?Usage: cf dns-list <zone_id> [type] [name]}"
  local type="${2:-}" name="${3:-}"
  local qs="?per_page=100"
  [[ "$type" ]] && qs+="&type=$type"
  [[ "$name" ]] && qs+="&name=$name"
  _get "/zones/$zone_id/dns_records$qs" | _jq_check '.result[] | {id, type, name, content, proxied, ttl}'
}

cmd_dns_create() {
  local zone_id="${1:?Usage: cf dns-create <zone_id> <type> <name> <content> [proxied] [ttl]}"
  local type="${2:?}" name="${3:?}" content="${4:?}"
  local proxied="${5:-false}" ttl="${6:-1}"
  local data
  data=$(jq -n --arg t "$type" --arg n "$name" --arg c "$content" \
    --argjson p "$proxied" --argjson ttl "$ttl" \
    '{type:$t, name:$n, content:$c, proxied:$p, ttl:$ttl}')
  _post "/zones/$zone_id/dns_records" "$data" | _jq_check '.result | {id, type, name, content, proxied, ttl}'
}

cmd_dns_update() {
  local zone_id="${1:?Usage: cf dns-update <zone_id> <record_id> <type> <name> <content> [proxied] [ttl]}"
  local record_id="${2:?}" type="${3:?}" name="${4:?}" content="${5:?}"
  local proxied="${6:-false}" ttl="${7:-1}"
  local data
  data=$(jq -n --arg t "$type" --arg n "$name" --arg c "$content" \
    --argjson p "$proxied" --argjson ttl "$ttl" \
    '{type:$t, name:$n, content:$c, proxied:$p, ttl:$ttl}')
  _put "/zones/$zone_id/dns_records/$record_id" "$data" | _jq_check '.result | {id, type, name, content, proxied, ttl}'
}

cmd_dns_delete() {
  local zone_id="${1:?Usage: cf dns-delete <zone_id> <record_id>}"
  local record_id="${2:?}"
  _delete "/zones/$zone_id/dns_records/$record_id" | _jq_check '.'
}

cmd_dns_export() {
  local zone_id="${1:?Usage: cf dns-export <zone_id>}"
  _get "/zones/$zone_id/dns_records?per_page=500" | _jq_check '[.result[] | {type, name, content, proxied, ttl, priority}]'
}

cmd_dns_import() {
  local zone_id="${1:?Usage: cf dns-import <zone_id> <file.json>}"
  local file="${2:?}"
  local count=0
  while IFS= read -r rec; do
    _post "/zones/$zone_id/dns_records" "$rec" | _jq_check '.result | {id, type, name, content}' 2>/dev/null
    ((count++))
  done < <(jq -c '.[]' "$file")
  echo "Imported $count records" >&2
}

# --- zone settings ---

cmd_settings_list() {
  local zone_id="${1:?Usage: cf settings-list <zone_id>}"
  _get "/zones/$zone_id/settings" | _jq_check '.result[] | {id, value}'
}

cmd_setting_get() {
  local zone_id="${1:?Usage: cf setting-get <zone_id> <setting_id>}"
  local setting="${2:?}"
  _get "/zones/$zone_id/settings/$setting" | _jq_check '.result | {id, value}'
}

cmd_setting_set() {
  local zone_id="${1:?Usage: cf setting-set <zone_id> <setting_id> <value>}"
  local setting="${2:?}" value="${3:?}"
  local data
  data=$(jq -n --arg v "$value" '{value:$v}')
  _patch "/zones/$zone_id/settings/$setting" "$data" | _jq_check '.result | {id, value}'
}

# --- SSL ---

cmd_ssl_get() {
  local zone_id="${1:?Usage: cf ssl-get <zone_id>}"
  _get "/zones/$zone_id/settings/ssl" | _jq_check '.result | {id, value}'
}

cmd_ssl_set() {
  local zone_id="${1:?Usage: cf ssl-set <zone_id> <off|flexible|full|strict>}"
  local mode="${2:?}"
  cmd_setting_set "$zone_id" "ssl" "$mode"
}

# --- cache ---

cmd_cache_purge() {
  local zone_id="${1:?Usage: cf cache-purge <zone_id> [url1 url2 ...]}"
  shift
  local data
  if [[ $# -eq 0 ]]; then
    data='{"purge_everything":true}'
  else
    data=$(printf '%s\n' "$@" | jq -R . | jq -sc '{files:.}')
  fi
  _post "/zones/$zone_id/purge_cache" "$data" | _jq_check '.result'
}

# --- page rules ---

cmd_pagerules_list() {
  local zone_id="${1:?Usage: cf pagerules-list <zone_id>}"
  _get "/zones/$zone_id/pagerules" | _jq_check '.result[] | {id, status, targets, actions}'
}

# --- firewall rules (WAF custom rules) ---

cmd_firewall_list() {
  local zone_id="${1:?Usage: cf firewall-list <zone_id>}"
  _get "/zones/$zone_id/firewall/rules" | _jq_check '.result[] | {id, description, action, filter: .filter.expression}'
}

cmd_firewall_create() {
  local zone_id="${1:?Usage: cf firewall-create <zone_id> <expression> <action> [description]}"
  local expression="${2:?}" action="${3:?}" description="${4:-}"
  local data
  data=$(jq -n --arg expr "$expression" --arg act "$action" --arg desc "$description" \
    '[{filter: {expression: $expr}, action: $act, description: $desc}]')
  _post "/zones/$zone_id/firewall/rules" "$data" | _jq_check '.result[] | {id, action, description, filter: .filter.expression}'
}

cmd_firewall_delete() {
  local zone_id="${1:?Usage: cf firewall-delete <zone_id> <rule_id>}"
  local rule_id="${2:?}"
  _delete "/zones/$zone_id/firewall/rules/$rule_id" | _jq_check '.'
}

# --- WAF managed rules ---

cmd_waf_rules() {
  local zone_id="${1:?Usage: cf waf-rules <zone_id>}"
  _get "/zones/$zone_id/firewall/waf/packages?per_page=100" | _jq_check '.result[] | {id, name, description, detection_mode}'
}

cmd_waf_overrides() {
  local zone_id="${1:?Usage: cf waf-overrides <zone_id>}"
  _get "/zones/$zone_id/firewall/waf/overrides" | _jq_check '.result[] | {id, description, urls, rules}'
}

# --- rate limits ---

cmd_rate_limits() {
  local zone_id="${1:?Usage: cf rate-limits <zone_id>}"
  _get "/zones/$zone_id/rate_limits?per_page=100" | _jq_check '.result[] | {id, disabled, description, threshold, period, action: .action.mode}'
}

# --- IP access rules (account-level) ---

cmd_ip_list() {
  local acct
  acct=$(_require_acct)
  _get "/accounts/$acct/firewall/access_rules/rules?per_page=100" | _jq_check '.result[] | {id, mode, configuration, notes}'
}

cmd_ip_block() {
  local acct
  acct=$(_require_acct)
  local ip="${1:?Usage: cf ip-block <ip> [note]}"
  local note="${2:-Blocked via cf cli}"
  local data
  data=$(jq -n --arg ip "$ip" --arg note "$note" \
    '{mode:"block", configuration:{target:"ip", value:$ip}, notes:$note}')
  _post "/accounts/$acct/firewall/access_rules/rules" "$data" | _jq_check '.result | {id, mode, configuration, notes}'
}

cmd_ip_allow() {
  local acct
  acct=$(_require_acct)
  local ip="${1:?Usage: cf ip-allow <ip> [note]}"
  local note="${2:-Allowed via cf cli}"
  local data
  data=$(jq -n --arg ip "$ip" --arg note "$note" \
    '{mode:"whitelist", configuration:{target:"ip", value:$ip}, notes:$note}')
  _post "/accounts/$acct/firewall/access_rules/rules" "$data" | _jq_check '.result | {id, mode, configuration, notes}'
}

# --- tunnels ---

cmd_tunnels_list() {
  local acct
  acct=$(_require_acct)
  _get "/accounts/$acct/cfd_tunnel" | _jq_check '.result[] | {id, name, status, created_at}'
}

cmd_tunnel_get() {
  local acct
  acct=$(_require_acct)
  local tunnel_id="${1:?Usage: cf tunnel-get <tunnel_id>}"
  _get "/accounts/$acct/cfd_tunnel/$tunnel_id" | _jq_check '.result'
}

cmd_tunnel_create() {
  local acct
  acct=$(_require_acct)
  local name="${1:?Usage: cf tunnel-create <name>}"
  local secret
  secret=$(openssl rand -base64 32)
  local data
  data=$(jq -n --arg n "$name" --arg s "$secret" '{name:$n, tunnel_secret:$s, config_src:"cloudflare"}')
  _post "/accounts/$acct/cfd_tunnel" "$data" | _jq_check '.result | {id, name, status, created_at}'
}

cmd_tunnel_delete() {
  local acct
  acct=$(_require_acct)
  local tunnel_id="${1:?Usage: cf tunnel-delete <tunnel_id>}"
  _delete "/accounts/$acct/cfd_tunnel/$tunnel_id" | _jq_check '.'
}

# --- tunnel configuration ---

cmd_tunnel_config_get() {
  local acct
  acct=$(_require_acct)
  local tunnel_id="${1:?Usage: cf tunnel-config-get <tunnel_id>}"
  _get "/accounts/$acct/cfd_tunnel/$tunnel_id/configurations" | _jq_check '.result'
}

cmd_tunnel_config_set() {
  local acct
  acct=$(_require_acct)
  local tunnel_id="${1:?Usage: cf tunnel-config-set <tunnel_id> <json_file>}"
  local json_file="${2:?}"
  local data
  data=$(cat "$json_file")
  _put "/accounts/$acct/cfd_tunnel/$tunnel_id/configurations" "$data" | _jq_check '.result'
}

cmd_tunnel_route_add() {
  local acct
  acct=$(_require_acct)
  local tunnel_id="${1:?Usage: cf tunnel-route-add <tunnel_id> <hostname> <service> [path]}"
  local hostname="${2:?}" service="${3:?}" path="${4:-}"
  # Fetch existing config
  local existing
  existing=$(_get "/accounts/$acct/cfd_tunnel/$tunnel_id/configurations" | jq '.result.config // {"ingress":[]}')
  # Build new ingress rule
  local new_rule
  if [[ -n "$path" ]]; then
    new_rule=$(jq -n --arg h "$hostname" --arg s "$service" --arg p "$path" \
      '{hostname:$h, path:$p, service:$s}')
  else
    new_rule=$(jq -n --arg h "$hostname" --arg s "$service" \
      '{hostname:$h, service:$s}')
  fi
  # Insert before catch-all (last entry), or append
  local updated
  updated=$(echo "$existing" | jq --argjson rule "$new_rule" '
    if (.ingress | length) > 0 and (.ingress[-1] | has("hostname") | not)
    then .ingress = (.ingress[:-1] + [$rule] + [.ingress[-1]])
    else .ingress += [$rule]
    end
  ')
  local payload
  payload=$(jq -n --argjson c "$updated" '{config:$c}')
  _put "/accounts/$acct/cfd_tunnel/$tunnel_id/configurations" "$payload" | _jq_check '.result'
}

cmd_tunnel_route_remove() {
  local acct
  acct=$(_require_acct)
  local tunnel_id="${1:?Usage: cf tunnel-route-remove <tunnel_id> <hostname>}"
  local hostname="${2:?}"
  local existing
  existing=$(_get "/accounts/$acct/cfd_tunnel/$tunnel_id/configurations" | jq '.result.config // {"ingress":[]}')
  local updated
  updated=$(echo "$existing" | jq --arg h "$hostname" \
    '.ingress = [.ingress[] | select(.hostname != $h)]')
  local payload
  payload=$(jq -n --argjson c "$updated" '{config:$c}')
  _put "/accounts/$acct/cfd_tunnel/$tunnel_id/configurations" "$payload" | _jq_check '.result'
}

cmd_tunnel_connections() {
  local acct
  acct=$(_require_acct)
  local tunnel_id="${1:?Usage: cf tunnel-connections <tunnel_id>}"
  _get "/accounts/$acct/cfd_tunnel/$tunnel_id/connections" | _jq_check '.result[] | {id, client_id, colo_name, is_pending_reconnect, opened_at}'
}

cmd_tunnel_token() {
  local acct
  acct=$(_require_acct)
  local tunnel_id="${1:?Usage: cf tunnel-token <tunnel_id>}"
  _get "/accounts/$acct/cfd_tunnel/$tunnel_id/token" | _jq_check -r '.result'
}

# --- workers ---

cmd_workers_list() {
  local acct
  acct=$(_require_acct)
  _get "/accounts/$acct/workers/scripts" | _jq_check '.result[] | {id, etag, created_on, modified_on}'
}

cmd_worker_get() {
  local acct
  acct=$(_require_acct)
  local name="${1:?Usage: cf worker-get <name>}"
  _get "/accounts/$acct/workers/scripts/$name" | _jq_check '.'
}

cmd_worker_routes() {
  local zone_id="${1:?Usage: cf worker-routes <zone_id>}"
  _get "/zones/$zone_id/workers/routes" | _jq_check '.result[] | {id, pattern, script}'
}

cmd_worker_route_create() {
  local zone_id="${1:?Usage: cf worker-route-create <zone_id> <pattern> <script>}"
  local pattern="${2:?}" script="${3:?}"
  local data
  data=$(jq -n --arg p "$pattern" --arg s "$script" '{pattern:$p, script:$s}')
  _post "/zones/$zone_id/workers/routes" "$data" | _jq_check '.result | {id, pattern, script}'
}

# --- Access (Zero Trust) ---

cmd_access_apps() {
  local acct
  acct=$(_require_acct)
  local zone_or_acct="${1:-}"
  if [[ -n "$zone_or_acct" ]]; then
    _get "/zones/$zone_or_acct/access/apps" | _jq_check '.result[] | {id, name, domain, type, session_duration}'
  else
    _get "/accounts/$acct/access/apps" | _jq_check '.result[] | {id, name, domain, type, session_duration}'
  fi
}

cmd_access_policies() {
  local acct
  acct=$(_require_acct)
  local app_id="${1:?Usage: cf access-policies <app_id>}"
  _get "/accounts/$acct/access/apps/$app_id/policies" | _jq_check '.result[] | {id, name, decision, precedence}'
}

cmd_access_policy_detail() {
  local acct
  acct=$(_require_acct)
  local app_id="${1:?Usage: cf access-policy-detail <app_id> <policy_id>}"
  local policy_id="${2:?}"
  _get "/accounts/$acct/access/apps/$app_id/policies/$policy_id" | _jq_check '.result'
}

cmd_access_app_create() {
  local acct
  acct=$(_require_acct)
  local domain="${1:?Usage: cf access-app-create <domain> <name> [session_duration]}"
  local name="${2:?}"
  local session_duration="${3:-24h}"
  local data
  data=$(jq -n --arg d "$domain" --arg n "$name" --arg sd "$session_duration" \
    '{type:"self_hosted", name:$n, domain:$d, session_duration:$sd}')
  _post "/accounts/$acct/access/apps" "$data" | _jq_check '.result | {id, name, domain, type, session_duration}'
}

cmd_access_policy_create() {
  local acct
  acct=$(_require_acct)
  local app_id="${1:?Usage: cf access-policy-create <app_id> <name> <decision> <include_json>}"
  local name="${2:?}"
  local decision="${3:?}"
  local include_json="${4:?}"  # JSON array of include rules, e.g. '[{"email_domain":{"domain":"example.com"}}]'
  local data
  data=$(jq -n --arg n "$name" --arg d "$decision" --argjson inc "$include_json" \
    '{name:$n, decision:$d, include:$inc, precedence:1}')
  _post "/accounts/$acct/access/apps/$app_id/policies" "$data" | _jq_check '.result | {id, name, decision, precedence}'
}

cmd_access_policy_clone() {
  local acct
  acct=$(_require_acct)
  local src_app_id="${1:?Usage: cf access-policy-clone <source_app_id> <target_app_id>}"
  local tgt_app_id="${2:?}"
  # Fetch all policies from source app and recreate on target
  local policies
  policies=$(_get "/accounts/$acct/access/apps/$src_app_id/policies" | jq '.result')
  local count=0
  echo "$policies" | jq -c '.[]' | while IFS= read -r pol; do
    local data
    data=$(echo "$pol" | jq '{name, decision, include, exclude: (.exclude // []), require: (.require // []), precedence}')
    _post "/accounts/$acct/access/apps/$tgt_app_id/policies" "$data" | _jq_check '.result | {id, name, decision}' 2>/dev/null
    ((count++))
  done
  echo "Cloned policies from $src_app_id to $tgt_app_id" >&2
}

# --- redirect rules ---

cmd_redirects_list() {
  local zone_id="${1:?Usage: cf redirects-list <zone_id>}"
  _get "/zones/$zone_id/rulesets/phases/http_request_redirect/entrypoint" | _jq_check '.result.rules[] | {id, description, action, expression: .expression}'
}

cmd_redirect_create() {
  local zone_id="${1:?Usage: cf redirect-create <zone_id> <source> <target> [status_code]}"
  local source="${2:?}" target="${3:?}" status_code="${4:-301}"
  local data
  data=$(jq -n --arg src "$source" --arg tgt "$target" --argjson sc "$status_code" '{
    rules: [{
      action: "redirect",
      action_parameters: {
        from_value: {
          status_code: $sc,
          target_url: {value: $tgt},
          preserve_query_string: false
        }
      },
      expression: ("http.request.uri.path eq \"" + $src + "\""),
      enabled: true
    }]
  }')
  _post "/zones/$zone_id/rulesets/phases/http_request_redirect/entrypoint/rules" "$data" | _jq_check '.result'
}

# --- R2 storage ---

cmd_r2_buckets() {
  local acct
  acct=$(_require_acct)
  _get "/accounts/$acct/r2/buckets" | _jq_check '.result.buckets[] | {name, creation_date}'
}

cmd_r2_bucket_create() {
  local acct
  acct=$(_require_acct)
  local name="${1:?Usage: cf r2-bucket-create <name>}"
  local data
  data=$(jq -n --arg n "$name" '{name:$n}')
  _post "/accounts/$acct/r2/buckets" "$data" | _jq_check '.result'
}

cmd_r2_bucket_delete() {
  local acct
  acct=$(_require_acct)
  local name="${1:?Usage: cf r2-bucket-delete <name>}"
  _delete "/accounts/$acct/r2/buckets/$name" | _jq_check '.'
}

# --- pages ---

cmd_pages_list() {
  local acct
  acct=$(_require_acct)
  _get "/accounts/$acct/pages/projects" | _jq_check '.result[] | {name, subdomain, domains, created_on, latest_deployment: .latest_deployment.id}'
}

cmd_pages_get() {
  local acct
  acct=$(_require_acct)
  local name="${1:?Usage: cf pages-get <name>}"
  _get "/accounts/$acct/pages/projects/$name" | _jq_check '.result | {name, subdomain, domains, created_on, source}'
}

cmd_pages_deployments() {
  local acct
  acct=$(_require_acct)
  local name="${1:?Usage: cf pages-deployments <name>}"
  _get "/accounts/$acct/pages/projects/$name/deployments" | _jq_check '.result[] | {id, environment, url, created_on, latest_stage: .latest_stage.name}'
}

# --- certificates ---

cmd_certs_list() {
  local zone_id="${1:?Usage: cf certs-list <zone_id>}"
  _get "/zones/$zone_id/ssl/certificate_packs" | _jq_check '.result[] | {id, type, status, hosts, validity_days}'
}

cmd_origin_certs() {
  local acct
  acct=$(_require_acct)
  _get "/certificates?per_page=100" | _jq_check '.result[] | {id, hostname, expires_on, status}'
}

# --- load balancing ---

cmd_lb_pools() {
  local acct
  acct=$(_require_acct)
  _get "/accounts/$acct/load_balancers/pools" | _jq_check '.result[] | {id, name, enabled, healthy: .healthy, origins: [.origins[] | {name, address, enabled, healthy: .healthy}]}'
}

cmd_lb_monitors() {
  local acct
  acct=$(_require_acct)
  _get "/accounts/$acct/load_balancers/monitors" | _jq_check '.result[] | {id, type, description, method, path, interval, retries, timeout}'
}

# --- domain registration ---

cmd_registrar_domains() {
  local acct
  acct=$(_require_acct)
  _get "/accounts/$acct/registrar/domains" | _jq_check '.result[] | {name, status, expires_at, auto_renew, locked}'
}

cmd_registrar_domain_get() {
  local acct
  acct=$(_require_acct)
  local domain="${1:?Usage: cf registrar-domain-get <domain>}"
  _get "/accounts/$acct/registrar/domains/$domain" | _jq_check '.result'
}

# --- audit log ---

cmd_audit_log() {
  local acct
  acct=$(_require_acct)
  local hours="${1:-24}"
  local since
  since=$(date -u -v-"${hours}H" "+%Y-%m-%dT%H:%M:%SZ" 2>/dev/null \
    || date -u --date="${hours} hours ago" "+%Y-%m-%dT%H:%M:%SZ")
  _get "/accounts/$acct/audit_logs?since=$since&per_page=100" \
    | _jq_check '.result[] | {id, action: .action.type, resource: .resource.type, actor: .actor.email, when: .when}'
}

# --- token verify ---

cmd_verify() {
  _get "/user/tokens/verify" | _jq_check '.result'
}

# --- analytics ---

cmd_analytics() {
  local zone_id="${1:?Usage: cf analytics <zone_id> [since]}"
  local since="${2:--1440}"  # default last 24h in minutes
  _get "/zones/$zone_id/analytics/dashboard?since=$since" | _jq_check '.result.totals'
}

# --- token management (requires Global API Key) ---

# Global API Key auth uses different headers
_global_curl() {
  local email="${CLOUDFLARE_EMAIL:?Set CLOUDFLARE_EMAIL for token management}"
  local key="${CLOUDFLARE_GLOBAL_KEY:?Set CLOUDFLARE_GLOBAL_KEY for token management}"
  curl -sS -H "X-Auth-Email: $email" -H "X-Auth-Key: $key" -H "Content-Type: application/json" "$@"
}

_global_get()  { _global_curl "$CF_API$1"; }
_global_post() { _global_curl -X POST -d "$2" "$CF_API$1"; }
_global_delete() { _global_curl -X DELETE "$CF_API$1"; }

# Permission group ID lookups — functions to avoid set -u issues with associative arrays

_zone_perm() {
  case "$1" in
    dns-read)             echo "82e64a83756745bbbb1c9c2701bf816b" ;;
    dns-write)            echo "4755a26eedb94da69e1066d98aa820be" ;;
    zone-read)            echo "c8fed203ed3043cba015a93ad1616f1f" ;;
    zone-write)           echo "e6d2666161e84845a636613608cee8d5" ;;
    zone-settings-read)   echo "0a6cfe8cd3ed445e918579e2fb13087b" ;;
    zone-settings-write)  echo "c4df38be41c247b3b4b7702e76eadae0" ;;
    *) return 1 ;;
  esac
}

_acct_perm() {
  case "$1" in
    tunnel-read)           echo "efea2ab8357b47888938f101ae5e053f" ;;
    tunnel-write)          echo "c07321b023e944ff818fec44d8203567" ;;
    access-apps-read)      echo "2dd44e425a914fb98f8d1ddbbcd66915" ;;
    access-apps-write)     echo "ad7a6f88896d498f98eb30592abfbbf4" ;;
    access-policies-read)  echo "7ea222f6d5064cfa89ea366d7c1fee89" ;;
    access-policies-write) echo "1e13c5124ca64b72b1969a67e8829049" ;;
    r2-write)              echo "3321797e52e94e3fbb2fae9d2e5c6654" ;;
    workers-write)         echo "e086da7e2179491d91ee5f35b3ca210a" ;;
    pages-write)           echo "7b1e411b4d2346e1ac9a76b66ec1d52b" ;;
    firewall-read)         echo "de7a688cc47d43bd9ea700b467a09c96" ;;
    firewall-write)        echo "a416acf9ef5a4af19fb11ed3b96b1fe6" ;;
    audit-read)            echo "b05b28e839c54467a7d6cba5d3abb5a3" ;;
    *) return 1 ;;
  esac
}

_expand_preset() {
  case "$1" in
    dns)      echo "dns-write,zone-read" ;;
    tunnels)  echo "tunnel-write" ;;
    access)   echo "access-apps-write,access-policies-write" ;;
    security) echo "firewall-write" ;;
    r2)       echo "r2-write" ;;
    workers)  echo "workers-write" ;;
    pages)    echo "pages-write" ;;
    readonly) echo "dns-read,zone-read,tunnel-read,access-apps-read,access-policies-read,firewall-read,audit-read" ;;
    full)     echo "dns-write,zone-read,zone-write,zone-settings-write,tunnel-write,access-apps-write,access-policies-write,firewall-write,r2-write,workers-write,pages-write,audit-read" ;;
    infra)    echo "dns-write,zone-read,tunnel-write,access-apps-write,access-policies-write" ;;
    *) return 1 ;;
  esac
}

cmd_token_create() {
  local name="${1:?Usage: cf token-create <name> <presets|perm-keys> [zone_id]}"
  local perms_str="${2:?Provide preset names or perm keys, comma-separated. Presets: dns,tunnels,access,security,r2,workers,pages,readonly,full,infra}"
  local zone_id="${3:-}"
  local acct
  acct=$(_require_acct)

  # Resolve presets and perm keys into a flat list
  local resolved=""
  IFS=',' read -ra items <<< "$perms_str"
  for p in "${items[@]}"; do
    p=$(echo "$p" | xargs)  # trim
    local expanded
    if expanded=$(_expand_preset "$p" 2>/dev/null); then
      resolved="${resolved:+$resolved,}$expanded"
    else
      resolved="${resolved:+$resolved,}$p"
    fi
  done

  # Categorize into zone and account perm IDs
  local zone_perm_ids=()
  local acct_perm_ids=()
  IFS=',' read -ra final_list <<< "$resolved"
  for p in "${final_list[@]}"; do
    p=$(echo "$p" | xargs)
    local pid
    if pid=$(_zone_perm "$p" 2>/dev/null); then
      zone_perm_ids+=("$pid")
    elif pid=$(_acct_perm "$p" 2>/dev/null); then
      acct_perm_ids+=("$pid")
    else
      echo "Unknown permission: $p" >&2
      echo "Run 'cf token-presets' to see available presets and permissions" >&2
      return 1
    fi
  done

  # Deduplicate
  if [[ ${#zone_perm_ids[@]} -gt 0 ]]; then
    zone_perm_ids=($(printf '%s\n' "${zone_perm_ids[@]}" | sort -u))
  fi
  if [[ ${#acct_perm_ids[@]} -gt 0 ]]; then
    acct_perm_ids=($(printf '%s\n' "${acct_perm_ids[@]}" | sort -u))
  fi

  # Build policies
  local policies="[]"

  if [[ ${#zone_perm_ids[@]} -gt 0 ]]; then
    local zone_pg=""
    for id in "${zone_perm_ids[@]}"; do
      zone_pg+='{"id":"'"$id"'"},'
    done
    zone_pg="[${zone_pg%,}]"

    local zone_resource
    if [[ -n "$zone_id" ]]; then
      zone_resource='"com.cloudflare.api.account.zone.'"$zone_id"'":"*"'
    else
      zone_resource='"com.cloudflare.api.account.zone.*":"*"'
    fi
    policies=$(echo "$policies" | jq --argjson pg "$zone_pg" --arg zr "{$zone_resource}" \
      '. + [{"effect":"allow","resources":($zr | fromjson),"permission_groups":$pg}]')
  fi

  if [[ ${#acct_perm_ids[@]} -gt 0 ]]; then
    local acct_pg=""
    for id in "${acct_perm_ids[@]}"; do
      acct_pg+='{"id":"'"$id"'"},'
    done
    acct_pg="[${acct_pg%,}]"

    policies=$(echo "$policies" | jq --argjson pg "$acct_pg" --arg acct "$acct" \
      '. + [{"effect":"allow","resources":{("com.cloudflare.api.account." + $acct):"*"},"permission_groups":$pg}]')
  fi

  local payload
  payload=$(jq -n --arg n "$name" --argjson p "$policies" '{name:$n, policies:$p}')

  _global_post "/user/tokens" "$payload" | _jq_check '.result | {id, name, value, status}'
}

cmd_token_list() {
  _global_get "/user/tokens?per_page=50" | _jq_check '.result[] | {id, name, status, last_used_on}'
}

cmd_token_verify() {
  local token="${1:?Usage: cf token-verify <token_value>}"
  curl -sS -H "Authorization: Bearer $token" -H "Content-Type: application/json" \
    "$CF_API/user/tokens/verify" | _jq_check '.result'
}

cmd_token_revoke() {
  local token_id="${1:?Usage: cf token-revoke <token_id>}"
  _global_delete "/user/tokens/$token_id" | _jq_check '.'
}

cmd_token_presets() {
  cat <<'PRESETS_EOF'
Available presets:
  access       → access-apps-write,access-policies-write
  dns          → dns-write,zone-read
  infra        → dns-write,zone-read,tunnel-write,access-apps-write,access-policies-write
  full         → dns-write,zone-read,zone-write,zone-settings-write,tunnel-write,access-apps-write,access-policies-write,firewall-write,r2-write,workers-write,pages-write,audit-read
  pages        → pages-write
  r2           → r2-write
  readonly     → dns-read,zone-read,tunnel-read,access-apps-read,access-policies-read,firewall-read,audit-read
  security     → firewall-write
  tunnels      → tunnel-write
  workers      → workers-write

Zone permissions:   dns-read, dns-write, zone-read, zone-write, zone-settings-read, zone-settings-write
Account permissions: tunnel-read, tunnel-write, access-apps-read, access-apps-write, access-policies-read, access-policies-write, r2-write, workers-write, pages-write, firewall-read, firewall-write, audit-read
PRESETS_EOF
}

# --- help ---

cmd_help() {
  cat <<'EOF'
cf — Cloudflare API wrapper

Zones:
  zones [domain]                     List zones (filter by domain)
  zone-get <zone_id>                 Zone details
  zone-id <domain>                   Get zone ID from domain name

DNS:
  dns-list <z> [type] [name]         List DNS records
  dns-create <z> <type> <name> <content> [proxied] [ttl]
  dns-update <z> <rec_id> <type> <name> <content> [proxied] [ttl]
  dns-delete <z> <rec_id>            Delete a record
  dns-export <z>                     Export records as JSON
  dns-import <z> <file.json>         Import records from JSON

SSL & Settings:
  ssl-get <z>                        Current SSL mode
  ssl-set <z> <mode>                 Set SSL (off/flexible/full/strict)
  settings-list <z>                  All zone settings
  setting-get <z> <key>              Get a setting
  setting-set <z> <key> <val>        Update a setting

Cache:
  cache-purge <z> [urls...]          Purge URLs or everything

Tunnels (requires CLOUDFLARE_ACCOUNT_ID):
  tunnels-list                       List tunnels
  tunnel-get <id>                    Tunnel details
  tunnel-create <name>               Create a tunnel
  tunnel-delete <id>                 Delete a tunnel
  tunnel-config-get <id>             Get tunnel ingress configuration
  tunnel-config-set <id> <file.json> Set tunnel ingress config from file
  tunnel-route-add <id> <hostname> <service> [path]
                                     Add a route to tunnel ingress config
  tunnel-route-remove <id> <hostname>
                                     Remove a route from tunnel ingress config
  tunnel-connections <id>            List active tunnel connections
  tunnel-token <id>                  Get tunnel run token

Workers (requires CLOUDFLARE_ACCOUNT_ID):
  workers-list                       List Worker scripts
  worker-get <name>                  Get Worker script details
  worker-routes <zone_id>            List Worker routes for a zone
  worker-route-create <zone_id> <pattern> <script>
                                     Create Worker route

Access / Zero Trust (requires CLOUDFLARE_ACCOUNT_ID):
  access-apps [zone_id]              List Access applications
  access-policies <app_id>           List policies for an Access app
  access-policy-detail <app_id> <policy_id>
                                     Get full policy details (include/exclude rules)
  access-app-create <domain> <name> [session_duration]
                                     Create a new Access app (default: 24h session)
  access-policy-create <app_id> <name> <decision> <include_json>
                                     Create an Access policy with include rules
  access-policy-clone <src_app_id> <target_app_id>
                                     Clone all policies from one app to another

WAF / Security:
  waf-rules <zone_id>                List WAF managed rule packages
  waf-overrides <zone_id>            List WAF overrides
  firewall-list <zone_id>            List firewall rules
  firewall-create <zone_id> <expression> <action> [description]
                                     Create a firewall rule
  firewall-delete <zone_id> <rule_id>
                                     Delete a firewall rule
  rate-limits <zone_id>              List rate limiting rules
  ip-list                            List IP access rules (account)
  ip-block <ip> [note]               Block an IP (account)
  ip-allow <ip> [note]               Allow an IP (account)

Redirects:
  redirects-list <zone_id>           List redirect rules
  redirect-create <zone_id> <source> <target> [status_code]
                                     Create a redirect rule (default 301)

R2 Storage (requires CLOUDFLARE_ACCOUNT_ID):
  r2-buckets                         List R2 buckets
  r2-bucket-create <name>            Create an R2 bucket
  r2-bucket-delete <name>            Delete an R2 bucket

Pages (requires CLOUDFLARE_ACCOUNT_ID):
  pages-list                         List Pages projects
  pages-get <name>                   Get Pages project details
  pages-deployments <name>           List deployments for a project

Certificates:
  certs-list <zone_id>               List SSL certificate packs
  origin-certs                       List origin CA certificates (account)

Load Balancing (requires CLOUDFLARE_ACCOUNT_ID):
  lb-pools                           List load balancer pools
  lb-monitors                        List load balancer monitors

Domain Registration (requires CLOUDFLARE_ACCOUNT_ID):
  registrar-domains                  List registered domains
  registrar-domain-get <domain>      Get domain registration details

Audit Log (requires CLOUDFLARE_ACCOUNT_ID):
  audit-log [hours]                  Recent audit events (default: 24h)

Token Management (requires CLOUDFLARE_EMAIL + CLOUDFLARE_GLOBAL_KEY):
  token-create <name> <presets> [zone_id]
                                     Create a scoped API token
                                     Presets: dns,tunnels,access,security,r2,
                                       workers,pages,readonly,full,infra
                                     Or use raw keys: dns-write,tunnel-write,...
  token-list                         List all API tokens
  token-verify <token_value>         Verify a token is valid
  token-revoke <token_id>            Revoke/delete a token
  token-presets                      Show available presets and permissions

Other:
  pagerules-list <z>                 List page rules
  analytics <z> [since_min]          Zone analytics (default: 24h)
  verify                             Verify API token
  help                               This message
EOF
}

# --- dispatch ---

cmd="${1:-help}"
shift 2>/dev/null || true

case "$cmd" in
  help|--help|-h)         cmd_help ;;
  verify)                 cmd_verify "$@" ;;

  zones|zones-list)       cmd_zones_list "$@" ;;
  zone-get)               cmd_zone_get "$@" ;;
  zone-id)                cmd_zone_id "$@" ;;

  dns-list)               cmd_dns_list "$@" ;;
  dns-create)             cmd_dns_create "$@" ;;
  dns-update)             cmd_dns_update "$@" ;;
  dns-delete)             cmd_dns_delete "$@" ;;
  dns-export)             cmd_dns_export "$@" ;;
  dns-import)             cmd_dns_import "$@" ;;

  settings-list)          cmd_settings_list "$@" ;;
  setting-get)            cmd_setting_get "$@" ;;
  setting-set)            cmd_setting_set "$@" ;;
  ssl-get)                cmd_ssl_get "$@" ;;
  ssl-set)                cmd_ssl_set "$@" ;;

  cache-purge)            cmd_cache_purge "$@" ;;
  pagerules-list)         cmd_pagerules_list "$@" ;;

  firewall-list)          cmd_firewall_list "$@" ;;
  firewall-create)        cmd_firewall_create "$@" ;;
  firewall-delete)        cmd_firewall_delete "$@" ;;
  waf-rules)              cmd_waf_rules "$@" ;;
  waf-overrides)          cmd_waf_overrides "$@" ;;
  rate-limits)            cmd_rate_limits "$@" ;;
  ip-list)                cmd_ip_list "$@" ;;
  ip-block)               cmd_ip_block "$@" ;;
  ip-allow)               cmd_ip_allow "$@" ;;

  tunnels-list)           cmd_tunnels_list "$@" ;;
  tunnel-get)             cmd_tunnel_get "$@" ;;
  tunnel-create)          cmd_tunnel_create "$@" ;;
  tunnel-delete)          cmd_tunnel_delete "$@" ;;
  tunnel-config-get)      cmd_tunnel_config_get "$@" ;;
  tunnel-config-set)      cmd_tunnel_config_set "$@" ;;
  tunnel-route-add)       cmd_tunnel_route_add "$@" ;;
  tunnel-route-remove)    cmd_tunnel_route_remove "$@" ;;
  tunnel-connections)     cmd_tunnel_connections "$@" ;;
  tunnel-token)           cmd_tunnel_token "$@" ;;

  workers-list)           cmd_workers_list "$@" ;;
  worker-get)             cmd_worker_get "$@" ;;
  worker-routes)          cmd_worker_routes "$@" ;;
  worker-route-create)    cmd_worker_route_create "$@" ;;

  access-apps)            cmd_access_apps "$@" ;;
  access-policies)        cmd_access_policies "$@" ;;
  access-policy-detail)   cmd_access_policy_detail "$@" ;;
  access-app-create)      cmd_access_app_create "$@" ;;
  access-policy-create)   cmd_access_policy_create "$@" ;;
  access-policy-clone)    cmd_access_policy_clone "$@" ;;

  redirects-list)         cmd_redirects_list "$@" ;;
  redirect-create)        cmd_redirect_create "$@" ;;

  r2-buckets)             cmd_r2_buckets "$@" ;;
  r2-bucket-create)       cmd_r2_bucket_create "$@" ;;
  r2-bucket-delete)       cmd_r2_bucket_delete "$@" ;;

  pages-list)             cmd_pages_list "$@" ;;
  pages-get)              cmd_pages_get "$@" ;;
  pages-deployments)      cmd_pages_deployments "$@" ;;

  certs-list)             cmd_certs_list "$@" ;;
  origin-certs)           cmd_origin_certs "$@" ;;

  lb-pools)               cmd_lb_pools "$@" ;;
  lb-monitors)            cmd_lb_monitors "$@" ;;

  registrar-domains)      cmd_registrar_domains "$@" ;;
  registrar-domain-get)   cmd_registrar_domain_get "$@" ;;

  audit-log)              cmd_audit_log "$@" ;;
  token-create)           cmd_token_create "$@" ;;
  token-list)             cmd_token_list "$@" ;;
  token-verify)           cmd_token_verify "$@" ;;
  token-revoke)           cmd_token_revoke "$@" ;;
  token-presets)          cmd_token_presets "$@" ;;

  analytics)              cmd_analytics "$@" ;;

  *) echo "Unknown command: $cmd (try 'cf help')" >&2; exit 1 ;;
esac
