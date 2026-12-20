# Switch an Elasticsearch alias to a rebuilt index

After verifying the rebuilt index check `GET /_alias/vaclist`. If it targets `vacancylist4` submit both changes together to avoid an interval with no target.

```http
POST /_aliases
{
  "actions": [
    {
      "remove": {
        "index": "vacancylist4",
        "alias": "vaclist"
      }
    },
    {
      "add": {
        "index": "vacancylist5",
        "alias": "vaclist"
      }
    }
  ]
}
```

For a new alias send only the `add` action. Check the response and query the alias again. Switching the alias does not copy writes that arrived during the rebuild.
