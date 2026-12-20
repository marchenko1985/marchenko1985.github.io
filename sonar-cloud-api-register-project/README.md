# SonarCloud register GitHub repository via API

Going to fully automate SonarCloud in GitHub Actions

Ideally for any new project all we need to do is something like:

```yml
- uses: actions/sonar
  with:
    dotnet: '6.0'
    token: ${{ secrets.SONAR_TOKEN }}
```

And everything else will be handled automatically

And if with github action itself everything is convinient then the only missing part is addition of sonar cloud project

Set of API call to register new repository in sonarcloud

```bash
export SONAR_URL="https://sonarcloud.io"
export SONAR_TOKEN="************"
export SONAR_ORG="acme"
export GITHUB_ORG="contoso"
export REPO="demo"
export KEY="contoso_demo"
```

## Projects

### Search

```bash
curl -s -u "$SONAR_TOKEN:" "$SONAR_URL/api/projects/search?organization=$SONAR_ORG&q=$REPO"
```

**200 found**

```json
{
  "paging": { "pageIndex": 1, "pageSize": 100, "total": 1 },
  "components": [
    {
      "organization": "acme",
      "key": "contoso_demo",
      "name": "demo",
      "qualifier": "TRK",
      "visibility": "private",
      "lastAnalysisDate": "2021-11-17T22:18:11+0100",
      "revision": "27ea89546a654e4cf09b63719ee5b6daf72979c0"
    }
  ]
}
```

**200 not found**

```json
{
  "paging": { "pageIndex": 1, "pageSize": 100, "total": 0 },
  "components": []
}
```

**400**

```json
{
  "errors": [
    {
      "msg": "The 'organization' parameter is missing"
    }
  ]
}
```

### Create

```bash
curl -s -X POST -u "$SONAR_TOKEN:" "$SONAR_URL/api/projects/create" -d "name=$REPO&project=${GITHUB_ORG}_$REPO&organization=$SONAR_ORG&visibility=private"
```

**200 found**

```json
{
  "project": {
    "key": "contoso_demo",
    "name": "demo",
    "qualifier": "TRK",
    "visibility": "private"
  }
}
```

**400**

```json
{
  "errors": [
    {
      "msg": "Could not create Project, key already exists: contoso_demo"
    }
  ]
}
```

## Branches

### List

```bash
curl -s -X POST -u "$SONAR_TOKEN:" "$SONAR_URL/api/project_branches/list" -d "project=${GITHUB_ORG}_$REPO"
```

**200 found**

```json
{
  "branches": [
    {
      "name": "main",
      "isMain": false,
      "type": "SHORT",
      "mergeBranch": "master",
      "status": {
        "qualityGateStatus": "OK",
        "bugs": 0,
        "vulnerabilities": 0,
        "codeSmells": 0
      },
      "analysisDate": "2021-11-18T08:57:05+0100",
      "commit": {
        "sha": "27ea89546a654e4cf09b63719ee5b6daf72979c0"
      }
    },
    {
      "name": "master",
      "isMain": true,
      "type": "LONG",
      "status": {}
    }
  ]
}
```

**404**

```json
{
  "errors": [
    {
      "msg": "Component key 'contoso_demo' not found"
    }
  ]
}
```

### Delete

```bash
curl -s -X POST -u "$SONAR_TOKEN:" "$SONAR_URL/api/project_branches/delete" -d "project=${GITHUB_ORG}_$REPO&branch=main"
```

**200 found**

empty response

**404**

```json
{
  "errors": [
    {
      "msg": "Branch 'main' not found for project 'contoso_demo'"
    }
  ]
}
```

### Rename

```bash
curl -s -X POST -u "$SONAR_TOKEN:" "$SONAR_URL/api/project_branches/rename" -d "project=${GITHUB_ORG}_$REPO&name=main"
```

**200**

empty response

**404**

```json
{
  "errors": [
    {
      "msg": "Project key 'contoso_demo' not found"
    }
  ]
}
```

In my case I had repo with `main` bracnh and sonar expects `master` so need to delete main branch and rename master to main

Note: seems like api does not care about method and everywhere post can be used

Short note, how to get main branch name from git:

```bash
git symbolic-ref refs/remotes/origin/HEAD | sed 's@^refs/remotes/origin/@@'
```

So the action can be something like:

[Full example `action.yml`](action.yml)

Which allow use it as simple as:

```yml
name: main
on:
  push:
    branches: [main]
jobs:
  main:
    runs-on: ubuntu-latest
    steps:
      - uses: ./github/actions/actions-dotnet-sonar
        with:
          sonar_token: ${{ secrets.SONAR_TOKEN }}
          github_token: ${{ secrets.GITHUB_TOKEN }}
          dotnet_version: '6.0'
          sonar_org: demo
          # sonar_key: demo # automated with dedicated sonar registration action
```

And here is starting point for sonar registration action:

[Full example `sonar.ts`](sonar.ts)

## Links

- [SonarCloud Web API](https://sonarcloud.io/web_api)
