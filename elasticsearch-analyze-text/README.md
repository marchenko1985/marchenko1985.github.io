# ElasticSearch Analyze Text

stemm, tokenize

```ps1
Invoke-RestMethod -Uri [http://192.168.5.52:9200/cvlist/\_analyze](http://192.168.5.52:9200/cvlist/_analyze) -Body @{analyzer='my\_analyzer';text='Мама <b>мыла</b> раму и backup-илась в git-е'} | Select-Object -ExpandProperty tokens | Select-Object token
```
