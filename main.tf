###############################################################################
# tf_mod_infoblox_zone_delegated — main
#
# Thin, total renderer over the `infoblox_zone_delegated` (WAPI
# `zone_delegated`) object. Single resource named `this`.
#
# The only repeating block is `delegate_to` (zero-or-more remote name servers),
# rendered via a `dynamic` block driven by the `delegate_to` list variable. When
# the list is empty the block is omitted entirely and delegation is governed by
# `ns_group` instead — the variables.tf validation guarantees exactly one of the
# two is supplied. The schema exposes no operation timeouts, so there is no
# `timeouts` block here.
###############################################################################

resource "infoblox_zone_delegated" "this" {
 # IMMUTABLE — changing fqdn (or, for reverse zones, zone_format) forces
 # destroy/recreate (see variables.tf).
 fqdn = var.fqdn
 view = var.dns_view
 zone_format = var.zone_format

 # Delegation via a NIOS name server group; null when delegating via
 # delegate_to instead (exactly one is supplied — enforced by validation).
 ns_group = var.ns_group

 # Operational flags — defaults match the provider defaults (false).
 disable = var.disable
 locked = var.locked

 # Maps to the provider's `delegated_ttl`. null → omitted → inherit (ttlUndef).
 delegated_ttl = var.ttl

 # null is rendered as "unset"; the comment may be added/changed/removed later.
 comment = var.comment

 # Caller passes a map(string); encode only when non-empty so an unused EA map
 # never produces "{}" drift on subsequent plans.
 ext_attrs = length(var.ext_attrs) > 0 ? jsonencode(var.ext_attrs): null

 # Delegation via explicit remote name servers. Omitted entirely when the list
 # is empty (delegation then governed by ns_group). Both fields are required
 # within the block, so no try() guard is needed.
 dynamic "delegate_to" {
 for_each = var.delegate_to
 content {
 name = delegate_to.value.name
 address = delegate_to.value.address
 }
 }
}
