# Why an autonomous system does not define a domain’s IP range

I wanted to go from a domain name to a set of IP ranges. I looked up a DNS address, then an Internet Routing Registry route object and its `origin` field. In that example the origin was `AS13238`.

DNS gives addresses for that lookup at that time. A route object associates a prefix with an origin AS. Other prefixes registered for that AS may serve unrelated customers. A domain can also use multiple networks or a CDN.

For an allowlist use the provider’s published service ranges when available. An AS-wide list can both allow unrelated hosts and miss valid traffic.
