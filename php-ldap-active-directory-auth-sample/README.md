# What the PHP Active Directory login prototype did for WordPress

I tested a standalone PHP form first, then connected the same directory lookup to WordPress’s `authenticate` filter. The form bound to Active Directory, searched by `sAMAccountName` and displayed the matching account’s `displayName` and `mail`. I used LDAP version 3 with referrals disabled.

For the intranet plugin I looked up the WordPress login and created a local record when there was no match. My prototype assigned Editor automatically and special-cased user ID 1. Both choices are too broad for reuse. Treat directory authentication, local account linking and WordPress capabilities as separate decisions.

## Corrections to the old setup

- I had suggested `TLS_REQCERT never` in the Windows OpenLDAP configuration. That disables certificate verification. Configure the trusted CA and use a directory hostname covered by the certificate.
- Reject empty credentials before binding. Escape filter values with `ldap_escape` and `LDAP_ESCAPE_FILTER`, and require exactly one matching entry.
- Keep the directory password out of WordPress storage and logs. Link accounts using a verified stable identifier and give newly provisioned accounts only the intended permissions.

The original demo mixed a login form with account provisioning. I haven’t retained it as a drop-in authentication plugin.
