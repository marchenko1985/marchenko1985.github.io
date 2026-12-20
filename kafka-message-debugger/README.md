# Kafka Message Debugger

One day engineer came complaining that his consumer suddenly started to restart every few minutes

At the very end we have found that somehow health check from dotnet started to write plain text ping messages into topic

And consumer was not ready for that

Here is sample app that may be used to dramatically decrease research time of suche scenarious:

[Full example `main.go`](main.go)

It will connect to desired topic in kafka, read concrete message and try to deserialize it and print all details

```bash
env $(cat .env | xargs) go run main.go
```

Output will be something like:

```log
Topic:     VacancyView
Time:      2022-10-20 10:11:16.704 +0000 UTC

Partition: 0
Offset:    2186

Bytes:     [0 0 1 134 252 132 252 233 8 162 226 138 13 42 49 51 52 48 55 49 55 51 56 49 46 49 54 53 54 55 48 53 55 54 50]
*1340717381.1656705762
Magic:     true
Bytes:     [0 1 134 252]
Schema ID: 100092

Schema:
{"type":"record","name":"VacancyView","namespace":"KafkaModels","fields":[{"name":"VacancyId","type":"int","doc":"Vacancy identifier, sql: dbo.Vacancy.id, es: vaclist._id"},{"name":"UserId","type":"int","doc":"User identifier, dbo.EmailSource.id"},{"name":"ClientId","type":"string","doc":"Client identifier, '_ga' cookie being set by Google Analytics"}]}

Deserialized:
map[ClientId:1340717381.1656705762 UserId:13719697 VacancyId:9256706]
```

And if there wont be magic byte it will try to do its best to decode from json or plain text

[Original dependencies and project settings](dependencies.txt)
