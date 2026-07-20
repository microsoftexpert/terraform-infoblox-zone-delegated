###############################################################################
# tf_mod_infoblox_zone_delegated — variables
#
# A NIOS delegated zone (`zone_delegated`, WAPI object `zone_delegated`) hands
# authority for a subzone off to a set of remote name servers (or to a NIOS
# name server group). A delegated zone MUST be a subzone of an existing
# authoritative zone. This module wraps the single `infoblox_zone_delegated`
# resource.
#
# Variable order (house style):
# 1. fqdn — the primary identity
# 2. dns_view — the recurring parent scope (provider arg `view`)
# 3. required args — the delegation target: exactly one of `delegate_to`
# or `ns_group` must be supplied
# 4. optional config — zone_format, disable, locked
# 5. universal NIOS fields — comment, ext_attrs, ttl (provider `delegated_ttl`)
#
# DELEGATION RULE: NIOS requires that EITHER `delegate_to` OR `ns_group` be set
# — never both, never neither. A cross-field validation on `delegate_to`
# enforces this so the misconfiguration is caught at plan time, not by WAPI.
#
# NOTE ON TIMEOUTS: the `zone_delegated` schema exposes no operation timeouts,
# so there is no `timeouts` variable (consistent with tf_mod_infoblox_zone_auth
# and tf_mod_infoblox_network_view).
###############################################################################

variable "fqdn" {
 description = <<-EOT
 Name of this delegated DNS zone — the `fqdn` of the `zone_delegated` object.

 - Forward zones: FQDN format, e.g. "subdomain.example.com". The zone must be
 a subzone of an existing authoritative zone (e.g. "example.com").
 - Reverse zones: "address/cidr" format, e.g. "10.1.0.0/24" (IPV4) or
 "3001:db8::/64" (IPV6). The matching `zone_format` MUST be set for reverse
 zones (see `zone_format`).

 # IMMUTABLE — NIOS does not allow `fqdn` to be updated once the delegated
 zone exists. Changing this value forces Terraform to destroy and recreate
 the zone. Choose the name carefully before the first apply.

 Must be lowercase. NIOS DNS lookups are case-sensitive and capital letters
 cause silent lookup failures downstream.
 EOT
 type = string

 validation {
 condition = length(trimspace(var.fqdn)) > 0
 error_message = "fqdn must be a non-empty string (the delegated zone name / reverse-zone CIDR)."
 }

 validation {
 condition = var.fqdn == lower(var.fqdn)
 error_message = "fqdn must be lowercase. NIOS DNS lookups are case-sensitive and capital letters cause unexpected resolution failures."
 }
}

variable "dns_view" {
 description = <<-EOT
 The DNS view in NIOS that this delegated zone resides in (the provider's
 `view` argument). Defaults to "default" (the NIOS default DNS view).

 Wire this from tf_mod_infoblox_dns_view (its `dns_view` output) when placing
 the zone in a non-default view such as "external" or "internal".

 Note: the same `fqdn` may exist in more than one DNS view; the (fqdn, view)
 pair is what identifies the delegated zone.
 EOT
 type = string
 default = "default"

 validation {
 condition = length(trimspace(var.dns_view)) > 0
 error_message = "dns_view must be a non-empty string (use \"default\" for the NIOS default DNS view)."
 }
}

# ---------------------------------------------------------------------------
# Delegation target — supply EXACTLY ONE of `delegate_to` or `ns_group`.
# ---------------------------------------------------------------------------

variable "delegate_to" {
 description = <<-EOT
 The remote name servers that maintain the data for this delegated zone —
 the `delegate_to` repeating block of the `zone_delegated` object. NIOS
 forwards queries for the delegated subzone to these servers.

 Each entry is an object:
 - name: the FQDN of the remote name server (e.g.
 "ns-1488.awsdns-58.org"). Required.
 - address: the IP address of that name server (e.g. "10.1.1.1").
 Required.

 Supply EITHER `delegate_to` (one or more entries) OR `ns_group` — never
 both, never neither (see the validation below). Leave this as the default
 empty list when delegating via a name server group instead.

 Example:
 delegate_to = [
 { name = "ns-1488.awsdns-58.org", address = "10.1.1.1" },
 { name = "ns-2034.awsdns-62.co.uk", address = "10.10.1.1" },
 ]
 EOT
 type = list(object({
 name = string
 address = string
 }))
 default = []

 validation {
 # XOR: exactly one of delegate_to (non-empty) or ns_group (set) is allowed.
 condition = (length(var.delegate_to) > 0) != (var.ns_group != null)
 error_message = "Supply exactly one delegation target: either a non-empty delegate_to list OR ns_group — never both, never neither."
 }

 validation {
 condition = alltrue([for d in var.delegate_to: length(trimspace(d.name)) > 0 && length(trimspace(d.address)) > 0])
 error_message = "Every delegate_to entry must set a non-empty name (the remote name server FQDN) and address (its IP)."
 }

 validation {
 condition = alltrue([for d in var.delegate_to: d.name == lower(d.name)])
 error_message = "delegate_to[*].name must be lowercase. NIOS DNS lookups are case-sensitive and capital letters cause unexpected resolution failures."
 }
}

variable "ns_group" {
 description = <<-EOT
 Name of the NIOS name server group that serves DNS for this delegated zone
 (e.g. "demoGroup"). The group must already exist in the grid.

 Supply EITHER `ns_group` OR `delegate_to` — never both, never neither (the
 rule is enforced by the validation on `delegate_to`). Leave this null when
 delegating to explicit remote name servers via `delegate_to`.
 EOT
 type = string
 default = null

 validation {
 condition = var.ns_group == null ? true: length(trimspace(var.ns_group)) > 0
 error_message = "ns_group, when set, must be a non-empty string (the NIOS name server group name)."
 }
}

# ---------------------------------------------------------------------------
# Optional zone configuration
# ---------------------------------------------------------------------------

variable "zone_format" {
 description = <<-EOT
 The format of this zone. Determines how `fqdn` is interpreted.

 - "FORWARD" — a normal forward-mapping zone (`fqdn` is an FQDN). Default.
 - "IPV4" — an IPv4 reverse-mapping zone (`fqdn` is an "address/cidr").
 - "IPV6" — an IPv6 reverse-mapping zone (`fqdn` is an "address/cidr").

 # IMMUTABLE in practice — for a reverse zone the format is tied to the
 `fqdn` CIDR, and `fqdn` itself cannot be changed once set. Set this
 correctly for reverse zones before the first apply.
 EOT
 type = string
 default = "FORWARD"

 validation {
 condition = contains(["FORWARD", "IPV4", "IPV6"], var.zone_format)
 error_message = "zone_format must be one of: FORWARD, IPV4, IPV6."
 }
}

variable "disable" {
 description = <<-EOT
 Whether the delegated zone is disabled in NIOS. A disabled zone is not
 served. Defaults to false (the zone is active), matching the provider
 default so an unset value produces no drift.
 EOT
 type = bool
 default = false
}

variable "locked" {
 description = <<-EOT
 Whether other administrators are restricted from making conflicting changes
 to this zone. Defaults to false, matching the provider default.

 This flag is for administration purposes only — the zone continues to serve
 DNS data even when locked.
 EOT
 type = bool
 default = false
}

# ---------------------------------------------------------------------------
# Universal NIOS fields — present on every tf_mod_infoblox_* module.
# ---------------------------------------------------------------------------

variable "comment" {
 description = <<-EOT
 Human-readable description of this delegated zone in NIOS. Optional.

 null / omitted = no comment is set on the object. May be modified or removed
 on a later apply without recreating the zone.
 EOT
 type = string
 default = null
}

variable "ext_attrs" {
 description = <<-EOT
 NIOS Extensible Attributes (EAs) as a map of string key/value pairs.

 The module JSON-encodes this map before passing it to the provider's
 `ext_attrs` argument; callers always pass a plain `map(string)`, never a
 pre-encoded string. An empty map ({}) is encoded as `null` (the argument is
 omitted) so that unused EAs never appear as drift on subsequent plans.

 The EA keys used must already be defined in the NIOS grid (see the four
 required EAs in SCOPE.md / the module README).

 Example:
 {
 "Tenant ID" = "prod"
 "CMP Type" = "Terraform"
 "Cloud API Owned" = "True"
 }
 EOT
 type = map(string)
 default = {}
}

variable "ttl" {
 description = <<-EOT
 Time-to-live (seconds) for this delegated zone — mapped to the provider's
 `delegated_ttl` argument.

 - null / omitted = inherit (the provider's `ttlUndef`; appears as a negative
 value such as -1 in Terraform state — this is expected, not drift)
 - 0 = disable caching for this delegation
 - positive integer = explicit TTL in seconds

 Note the provider field is named `delegated_ttl`; this module exposes it as
 the universal `ttl` for consistency across the tf_mod_infoblox_* suite.
 EOT
 type = number
 default = null
}
