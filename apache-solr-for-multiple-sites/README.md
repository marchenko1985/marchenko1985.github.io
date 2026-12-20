# Serve two Solr 3.4 indexes from one Tomcat 7 installation

I deployed one WAR at two context paths. The context filename selected the URL and each `solr/home` pointed to a different copy of `example/solr`. Sharing the home directory would defeat the separation.

## Tomcat contexts

I put the distribution WAR in `/usr/share/tomcat7/lib/solr.war` outside the auto-deployed `webapps` directory. Give Tomcat read access to the configuration and write access to each data directory. Save this as `/etc/tomcat7/Catalina/localhost/example1.xml`.

```xml
<Context docBase="/usr/share/tomcat7/lib/solr.war">
  <Environment name="solr/home" type="java.lang.String" value="/srv/solr/example1" override="true" />
</Context>
```

Copy it to `example2.xml` and change the value to `/srv/solr/example2`. In XAMPP the equivalent directories were `C:\xampp\tomcat\lib` and `C:\xampp\tomcat\conf\Catalina\localhost`. Use Windows paths in both attributes there.

After restarting Tomcat I could open `http://localhost:8080/example1/admin/` and `http://localhost:8080/example2/admin/`. Test isolation by indexing one document and querying both. Keep admin endpoints private. I looked at [Tomcat valves](https://tomcat.apache.org/tomcat-7.0-doc/config/valve.html) and firewall rules and never got a realm working with the packaged `web.xml`.

## PHP search experiment

The [sample indexer](indexing.php.txt) batches documents and commits them. I removed the index-wide delete and aligned the old `/gensolr2/` URL with the first context. The [facet page](facets.php.txt) asks for counts on `cat`, `features`, `popularity`, `inStock` and `content_type`. Each selected value becomes a removable filter. The renderer skips zero counts.

These examples used the old [Solr PHP client](https://code.google.com/archive/p/solr-php-client/). Escape displayed terms and validate filters before using data from visitors. [Original video reference](https://youtu.be/-LD1aCxYODI).
