# Move one page to a new Kubernetes backend with an Exact Ingress path

The old site served four pages. I wanted to replace only `/about/` while keeping `/about/company/` on the original service. The first override moved both.

| Path | [Baseline](old.yml) | [First override](new.yml) | [Exact override](new2.yml) |
| --- | --- | --- | --- |
| `/` | Old | Old | Old |
| `/about/` | Old | New | New |
| `/about/company/` | Old | New | Old |
| `/contacts/` | Old | Old | Old |

The original controller treated `ImplementationSpecific` as a prefix here. I replaced that override with `path: /about/` and `pathType: Exact` and tested the same four paths. Check `/about` separately because the trailing slash matters. Removing the override let the old Ingress handle the page again.

The manifests assume a controller that combines routes from separate Ingresses on one host. Check other rewrite and regex annotations before relying on exact matching. In a second test I routed a sitemap to S3 through an ExternalName Service, set `upstream-vhost` to the regional S3 host and rewrote the path to include the bucket and object. See [external backends](../../../2022/10/ingress-external-ip/README.md).
