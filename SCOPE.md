# SCOPE — `terraform-infoblox-zone-delegated`

Lightweight scope for a **single-resource** module.

## Resource managed

| Resource | WAPI object | Name |
|---|---|---|
| `infoblox_zone_delegated` | `zone_delegated` | `this` |

This module manages exactly one delegated DNS zone. The parent authoritative
zone, DNS records, forward zones, and DNS views are **out of scope** — consume
them by reference (`dns_view` input, `fqdn` / `id` outputs, `depends_on` on the
parent `terraform-infoblox-zone-auth`).

## Consumes

| Input | Type | Source module |
|---|---|---|
| `dns_view` | `string` | `terraform-infoblox-dns-view` (its `dns_view` output); defaults to `"default"` |
| parent zone | (reference) | `terraform-infoblox-zone-auth` — the delegated `fqdn` must be a subzone of an existing authoritative zone (wire via `depends_on`) |

## Required NIOS permissions

| Role / License | Required for | Notes |
|---|---|---|
| **DNS Admin** (create/modify/delete on `zone_delegated`) | Normal create/update/delete of the delegated zone | Minimum role to use this module. |
| **Cloud Network Automation license** | Auto-provisioning the four required EAs | Not needed if the EAs already exist. |
| **Superuser** | Auto-creating the `Terraform Internal ID` EA; import flows | Only if the EA does not already exist. |

> ⚠️ This `zone_delegated` module does **not** itself require superuser. Superuser
> is only needed to auto-create the `Terraform Internal ID` EA when it is absent,
> and for the separate `infoblox_ip_allocation` / `infoblox_ip_association`
> resources. If your Terraform identity is not superuser, have an admin pre-create
> the four EAs before the first apply.

Auth is supplied at root/pipeline level via `INFOBLOX_SERVER`,
`INFOBLOX_USERNAME`, `INFOBLOX_PASSWORD` (+ `SSLMODE`, `WAPI_VERSION`). The module
declares only `required_providers` — never a `provider {}` block, never credentials.

## NIOS Prerequisites (four EAs)

| # | Extensible Attribute | Type |
|---|---|---|
| 1 | `Tenant ID` | String |
| 2 | `CMP Type` | String |
| 3 | `Cloud API Owned` | List (`True`, `False`) |
| 4 | `Terraform Internal ID` | String, read-only (CR flag) |

Created by the Cloud Network Automation license or manually via cURL against
**WAPI v2.12.3** (see README → NIOS Prerequisites). Without these EAs,
`terraform apply` fails with a connection/EA error.

## Emits

| Output | Description | Typically consumed by |
|---|---|---|
| `id` | **Primary.** WAPI object reference string of the delegated zone (e.g. `zone_delegated/ZG5z...:aws.example.com/default`). | Imports, reference-by-ID wiring |
| `fqdn` | Zone name as stored in NIOS (FQDN, or `address/cidr` for reverse). | Sibling DNS modules, operational reporting |
| `dns_view` | DNS view the zone resides in. | Sibling DNS modules |
| `zone_format` | `FORWARD` / `IPV4` / `IPV6`. | Reverse-zone consumers |
| `delegate_to` | List of `{ name, address }` remote name servers (empty when via `ns_group`). | Operational reporting |
| `ns_group` | Name server group (null when via `delegate_to`). | Operational reporting |
| `ttl` | `delegated_ttl` applied (negative = inherited/unset). | Operational reporting |
| `comment` | Zone comment (null if none). | Operational reporting |

## Provider gotchas (from authoring)

- **Exactly one delegation target** — NIOS requires **either** `delegate_to`
  (one or more remote name servers) **or** `ns_group`, never both, never neither.
  Enforced at plan time with an XOR `validation {}` on `delegate_to`:
  `(length(var.delegate_to) > 0) != (var.ns_group != null)`.
- **Must be a subzone of an authoritative zone** — the delegated `fqdn` has to
  fall under an existing `zone_auth`; otherwise the WAPI rejects the create.
  Sequence with `depends_on` on `terraform-infoblox-zone-auth`.
- **`fqdn` is immutable** — changing it forces destroy/recreate. `zone_format` is
  immutable in practice for reverse zones (tied to the `fqdn` CIDR).
- **Lowercase-only FQDNs** — NIOS DNS lookups are case-sensitive; uppercase in
  `fqdn` or any `delegate_to[*].name` causes silent resolution failures. Enforced
  via `validation {}`.
- **`ttl` maps to `delegated_ttl`** — `null` → inherit (`ttlUndef`, surfaces as a
  negative value like `-1` in state — expected, not drift); `0` → disable caching;
  positive integer → explicit seconds. Exposed as universal `ttl` for suite
  consistency.
- **`ext_attrs` is a JSON string** — module encodes `map(string)` via
  `jsonencode()` and uses the `length > 0 ? ... : null` guard so an empty map
  doesn't surface as `"{}"` drift.
- **`disable` / `locked` defaults match provider defaults** (`false`) — an unset
  value produces no drift. `locked` is administrative only; the zone keeps serving
  DNS while locked.
- **No `timeouts`** — the `zone_delegated` schema exposes no operation timeouts, so
  no `timeouts` variable/block (consistent with `terraform-infoblox-zone-auth`).
- **`Terraform Internal ID` EA** — stamped on first apply for drift detection when
  a NIOS ref changes outside Terraform; not written to state, never placed in a
  regular `ext_attrs` block. After `terraform import`, a new internal ID is
  assigned on first plan — do not destroy immediately after importing.
- **Eventual consistency** — the WAPI is eventually consistent; a follow-on read
  right after create may not see the delegated zone. Re-plan or sequence dependent
  modules with `depends_on`.
