# Test Apache mod_pagespeed filters and invalidate the rewrite cache

I tried the Apache module in an Ubuntu Trusty Vagrant guest. The module rewrote responses without changes to the application. My [archived setup](mod_pagespeed.zip) includes an old provisioning script and an admin endpoint. Treat it as a record of the experiment. Keep diagnostics off public networks.

I started with the [core filters](https://developers.google.com/speed/pagespeed/module/filters), including cache extension, image rewriting and CSS and JavaScript optimization. Then I added this group to the HTML5 Boilerplate `.htaccess` file.

```apache
ModPagespeedEnableFilters collapse_whitespace,insert_dns_prefetch,remove_comments,remove_quotes,trim_urls,elide_attributes,combine_heads,lazyload_images,inline_google_font_css,move_css_to_head,move_css_above_scripts
```

Check inline spacing, stylesheet order and image loading separately. Moving styles can change the cascade. Lazy loading can delay an image visible on first paint. I left script deferral and sprite generation out of the final list.

## Refresh cached output

In my installation, touching the cache marker requested invalidation.

```bash
sudo touch /var/cache/mod_pagespeed/cache.flush
```

Allow time for the module to notice the timestamp. Request the page again and inspect the output after rewritten assets have been regenerated.
