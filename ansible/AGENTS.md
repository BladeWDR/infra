# Repository Guidelines for AI Agents

These guidelines are tailored for AI coding assistants working in this repository. Follow them closely when developing, modifying, or testing Ansible tasks, playbooks, roles, and Docker service configurations.

---

## 1. Core Operating Rules

- **Direct Questions First**: If the user asks a direct question, prioritize answering it completely before proceeding with any other tasks.
- **Ansible Task Naming**: All task names **must** be a complete sentence ending in a period.
  - *Example*: `name: Ensure configuration directory exists.`
- **Ansible Handler Naming**: Handlers should be simpler action phrases and **must not** be complete sentences (no trailing period).
  - *Example*: `restart traefik`
- **Idempotency**: Maintaining idempotency is essential. Avoid bare `command` or `shell` tasks unless necessary, and always specify appropriate guards (`changed_when`, `creates`, `removes`, or condition checks).
- **Commit Messages**: Follow the **Conventional Commits** standard (e.g., `feat: ...`, `fix: ...`, `chore: ...`, `chore(deps): ...`).
- **Secrets & Vault**: Never expose or commit plaintext secrets. Secret variables belong in `secrets.yml` encrypted via Ansible Vault.
- **Capture Corrections as Lessons Learned**: If the user corrects an agent on any convention, procedure, preference, or technical pattern, immediately add that correction to **Section 6: Lessons Learned & User Corrections** to preserve the knowledge for future agent sessions.

---

## 2. Repository Structure

| Path | Description |
|---|---|
| `site.yml` | Primary orchestration playbook running plays by hostgroup and tags. |
| `hosts` | Inventory file organizing nodes into groups (`docker`, `servers`, `webservers`, `dns`, etc.). |
| `ansible.cfg` | Configuration specifying inventory, vault password file (`vaultpass`), remote user, and roles paths. |
| `services/` | Docker Compose fragments grouped by target hostname. |
| `roles/` | Custom and upstream roles (e.g., `ansible-role-docker-compose-generator`). |
| `group_vars/` | Group-level variables (e.g., `all/`, `docker/`, `dns/`, `nagios/`). |
| `host_vars/` | Host-specific variable overrides. |
| `secrets.yml` | Ansible Vault encrypted file containing sensitive variables. |
| `vaultpass` | Local vault password file used by Ansible (do not edit/expose). |
| `tools/` | Standalone utility scripts (e.g. `ping_hosts.sh`, `create_cnames`). |

---

## 3. Services & Docker Compose Architecture

All files under `services/` are modular compose file fragments managed by `ansible-role-docker-compose-generator`. They are merged into a single consolidated `compose.yaml` on the target remote system.

### Directory Layout
```text
services/
└── <target-hostname>/
    └── <service-name>/
        ├── compose.yaml          # Standard compose fragment
        └── config-<app>/         # Optional: configuration files to deploy
            ├── .dest             # Remote target directory path (supports Jinja2)
            └── config-files...   # Files copied as-is to destination
```

### Authoring Compose Fragments
- Each service directory must contain a `compose.yaml` file.
- Standard compose structure:
  ```yaml
  ---
  services:
    myservice:
      image: <image>:<tag>@sha256:<digest>
      container_name: myservice
      restart: unless-stopped
      networks:
        - traefik
      environment:
        - TZ={{ host_timezone }}
      volumes:
        - /apps/myservice/data:/data
  ```
- **Jinja2 Interpolation**: Variable interpolation is fully supported within compose fragments (e.g., `{{ host_timezone }}`, `{{ appdata_path }}`, `{{ TRAEFIK_HOST_DOMAIN }}`).
- **Config Directories (`config-*`)**:
  - The `.dest` file contains the remote target path (e.g., `{{ appdata_path }}/traefik/data`).
  - Files inside `config-*` are deployed directly to the specified destination path.
- **Disabling Services**: Services can be excluded on a host by listing them in `disabled_compose_files` under `host_vars` or `group_vars`:
  ```yaml
  disabled_compose_files:
    - service-name
  ```

---

## 4. Ansible Standards & Best Practices

- **FQCN (Fully Qualified Collection Names)**: Always use FQCNs for built-in and collection modules:
  - Prefer `ansible.builtin.apt`, `ansible.builtin.copy`, `ansible.builtin.file`, `ansible.builtin.systemd` over legacy short names.
- **Tag Conventions**:
  - The `compose` play in `site.yml` is tagged with both `compose` and `never`. It will **only** execute when explicitly requested using `--tags compose`.
  - Use tags when targeting specific subsystem updates (e.g., `--tags basics`, `--tags nagios`, `--tags docker`, `--tags tailscale`).
- **Targeting Hosts**: When applying changes, limit execution with `-l <hostname>` to avoid unintended changes across unrelated hosts.

---

## 5. Common Commands & Verification

### Syntax Check
Always run syntax verification before finalizing playbook changes:
```bash
ansible-playbook site.yml --syntax-check
```

### Deploying Compose Services
To deploy/update compose services for a specific host:
```bash
ansible-playbook site.yml --tags compose -l <hostname>
```

To automatically detect modified services from recent git changes (e.g. after merging PRs and running `git pull`) and target only those hosts:
```bash
./tools/deploy_compose.sh
```
*(Supports `-d` for dry run, `-y` to skip confirmation, `-p` for git pull diff, or passing extra Ansible flags like `--check`.)*

### Running Specific Roles/Tags
```bash
ansible-playbook site.yml --tags <tag_name> -l <hostname>
```

---

## 6. User Corrections

When the user corrects an agent approach, add or tighten one concrete rule here before ending the session. Keep this section short and prune rules that no longer matter.

- **Supply Chain Security vs. Auto-Merge**: Renovate automerges patch, minor, and digest updates (including Docker digests) via `packageRules` in the repo-root `renovate.json` — all docker stacks live in this repo, so the per-repo config is the right layer (not the global `roles/bladewdr.renovate/templates/renovate-config.j2`). The user reversed the former manual-review policy due to a deluge of vulnerability disclosures and the burden of manually patching 40+ docker stacks weekly. Major updates still require manual review.
- **Ansible Virtualenv**: Use the Ansible binaries from `../.venv/bin/` (one directory up from this repo, e.g. `../.venv/bin/ansible-playbook`, `../.venv/bin/ansible-doc`) rather than assuming `ansible*` is on `PATH`.
- **Local Service Detection**: When working with or deploying services, always account for newly added, untracked compose definitions in the working tree (not just committed or staged files).
- **Never Read `secrets.yml`**: Do not attempt to decrypt, view, or inspect `secrets.yml` (even to list variable names). Infer Jinja variable names from existing files in the repository or ask the user directly.
- **Terse comments**: Keep comments short and to the point. Do not embed incident references, dates, or "this caused X on YYYY-MM-DD" context in code/config comments — that rationale belongs in the commit message, not the file.
- **Untracked service dirs**: `services/hermes.bladewdr.xyz/` is untracked (new, not yet committed), so `git diff` shows nothing for it. Verify edits in such dirs with `grep` on the file directly, not `git diff`.
- **Traefik v3 `tls.options` is DYNAMIC config, not a CLI flag**: `--tls.options.default.*` flags fail at Traefik startup with `failed to decode configuration from flags: field not found, node: tls` (because `ValidateConfiguration` runs over *static* config, where `tls` is not a static field — `pkg/config/static/static_config.go` has no `TLS`). Define the option in a YAML file under `providers.file.directory` and reference it by name via `tls.options=tls13` on the router/entrypoint. `ansible-playbook --syntax-check` CANNOT catch a bad option — it's a Traefik runtime flag-decode error, not a YAML error.
- **Traefik v3 `minVersion`/`maxVersion` keys are `VersionTLS13`/`VersionTLS12`/`VersionTLS11`/`VersionTLS10` (NOT `TLS1.3`)**: defined in `pkg/tls/certificate.go` (`MinVersion`/`MaxVersion` maps). A wrong key like `TLS1.3` is silently ignored (`buildTLSConfig` does `MinVersion[tlsOption.MinVersion]` map lookup; absent key → `if ... exists` false → `conf.MinVersion`/`MaxVersion` never set → the option is a no-op, TLS 1.2 stays open). So `tls: options: tls13: {minVersion: VersionTLS13, maxVersion: VersionTLS13}` is the correct, working form to force TLS 1.3 only. CurveIDs also accept `X25519MLKEM768` (hybrid PQC), so forcing TLS 1.3 yields the opportunistic X25519 + X25519MLKEM768 key exchange Filippo's NSA advisory wants.
- **Traefik v3 Prometheus metric names (stable v3.0–v3.7, verified against `pkg/metrics/prometheus.go`)**: the alerting in `roles/bladewdr.monitoring/files/rules.yml` (`traefik` group) and the scrape/relabel in `roles/bladewdr.monitoring/templates/alloy-docker.j2` target each host's Traefik at `127.0.0.1:8082/metrics` (Alloy runs `network_mode: host`, so localhost reaches that host's Traefik) and tag `job`/`instance`/`host` = `monitoring_host_label` (`inventory_hostname_short`). Correct v3.x metric names — **do not use the look-alike wrong names**: cert expiry is the gauge `traefik_tls_certs_not_after` (NOT `traefik_tls_certificates_not_after_timestamp_seconds`); per-service requests are `traefik_service_requests_total` (labels `code`/`method`/`protocol`/`service`; NOT `traefik_server_requests_total`); backend-up is the gauge `traefik_service_server_up` (0/1, labels `service`/`url`, NO `up` label, only emitted for services with a healthcheck — NOT `traefik_service_server_up_total{up="false"}`); open connections is the gauge `traefik_open_connections` (labels `entrypoint`/`protocol` — NOT `traefik_tcp_open_connections_total`, so never `rate()` it). There is **no `traefik_certresolver_*` metric** — a cert-resolver-failure alert is a no-op; monitor cert expiry via `traefik_tls_certs_not_after` instead. Entrypoint names differ per host (`web`/`websecure` vs `http`/`https` on docker-ubuntu), so entrypoint-based alerts must stay host-agnostic (don't match the `entrypoint` label). Cert resolvers vary too (`letsencrypt` on most hosts, `zerossl` on docker-ubuntu), so any resolver match must be `resolver=~"letsencrypt|zerossl"`, not a hardcoded name. The 5xx-rate alert must guard the denominator with a `rate(traefik_service_requests_total[5m]) > 0` check to avoid a 0/0 false positive on idle hosts. The error-rate alert is two-tiered: `TraefikHighErrorRate` (warning, >10% 5xx) and `TraefikHighErrorRateCritical` (critical, >50% 5xx) so a near-total outage pings louder than a partial failure. Latency is watched via the histogram `traefik_service_request_duration_seconds_bucket` with `histogram_quantile(0.95/0.99, sum by (le, host) rate(...[5m])) > 5` — `TraefikHighLatencyP95` (slowest 5%) and `TraefikHighLatency` (slowest 1%), both 5s, each guarded by the same `rate(traefik_service_requests_total[5m]) > 0` traffic check so one slow call on an idle host does not page. The `traefik-metrics` router (`PathPrefix(\`/metrics\`)` → `prometheus@internal`, `entrypoints=websecure`) MUST carry an explicit `traefik.http.routers.traefik-metrics.priority=100`: the per-host `traefik` dashboard router uses `Host(\`<host>\`)` with no path constraint, which Traefik scores at priority ~33 and it would otherwise win the tie for `GET /metrics` on that host, forwarding to `api@internal` (no `/metrics` handler) → 404. A bare `PathPrefix(\`/metrics\`)` scores ~22, so without the explicit priority the metrics path 404s on any host whose dashboard router targets the same FQDN (docker01 was the victim). Hosts whose dashboard uses a distinct host (docker-ubuntu: `traefik-dashboard.<domain>`) are immune, which is why the latent bug only surfaced on docker01.


