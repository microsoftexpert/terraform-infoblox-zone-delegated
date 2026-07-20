###############################################################################
# tf_mod_infoblox_zone_delegated — outputs
#
# Primary output is `id`: the WAPI object reference string used for all
# cross-module wiring. `fqdn` and `dns_view` re-emit the zone identity in the
# exact shape downstream modules consume. The delegation target is re-emitted
# (`delegate_to`, `ns_group`) so callers can confirm which mechanism is active.
###############################################################################

output "id" {
 description = <<-EOT
 The WAPI object reference of the delegated zone (e.g.
 "zone_delegated/ZG5zLnpvbmUkLl9kZWZhdWx0...:subdomain.example.com/default").
 This is the canonical identifier; use it for imports and reference-by-ID
 wiring.
 EOT
 value = infoblox_zone_delegated.this.id
}

output "fqdn" {
 description = <<-EOT
 The delegated zone name as stored in NIOS (FQDN for forward zones,
 "address/cidr" for reverse zones).
 EOT
 value = infoblox_zone_delegated.this.fqdn
}

output "dns_view" {
 description = <<-EOT
 The DNS view this delegated zone resides in, named to match the `dns_view`
 input expected by sibling DNS modules. Wire this output into their
 `dns_view` argument to keep objects in the same view.
 EOT
 value = infoblox_zone_delegated.this.view
}

output "zone_format" {
 description = "The zone format (FORWARD, IPV4, or IPV6)."
 value = infoblox_zone_delegated.this.zone_format
}

output "delegate_to" {
 description = <<-EOT
 The set of remote name servers this zone delegates to — a list of
 { name, address } objects. Empty when delegation is via `ns_group` instead.
 EOT
 value = infoblox_zone_delegated.this.delegate_to
}

output "ns_group" {
 description = "The name server group serving this zone (null if delegation is via delegate_to)."
 value = infoblox_zone_delegated.this.ns_group
}

output "ttl" {
 description = <<-EOT
 The TTL (seconds) applied to the delegation, from the provider's
 `delegated_ttl`. A negative value indicates the inherited / unset (ttlUndef)
 state.
 EOT
 value = infoblox_zone_delegated.this.delegated_ttl
}

output "comment" {
 description = "The comment set on the delegated zone (null if none)."
 value = infoblox_zone_delegated.this.comment
}
