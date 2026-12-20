# Route NLog trace events to different console layouts and CSV

I wanted ordinary messages on the console, a detailed layout while processing a vacancy and a CSV row when preparing to unpublish one. I attached values to a single `LogEventInfo` so each target could format the same event independently.

```csharp
var entry = new LogEventInfo(LogLevel.Trace, logger.Name, "Upublish data generated");
entry.Properties["VacancyID"] = item["VacancyID"];
entry.Properties["job_title"] = post_data["job_title"];
entry.Properties["id"] = post_data["id"];
entry.Properties["PostData"] = "[omitted]";
logger.Log(entry);
```

The original copied every POST field. Use an explicit list to avoid logging credentials or personal data. These historical layouts use `event-context`. Newer NLog versions use `event-properties` for the same event data.

## Targets

```xml
<target name="unpublish" xsi:type="File" fileName="${basedir}/logs/unpublish.csv">
  <layout xsi:type="CSVLayout">
    <column name="name" layout="${event-context:item=job_title}" />
    <column name="rua_id" layout="${event-context:item=VacancyID}" />
    <column name="habr_id" layout="${event-context:item=id}" />
    <column name="post_data" layout="${event-context:item=PostData}"/>
  </layout>
</target>

<target xsi:type="ColoredConsole" name="console_default" layout="${message}${newline}"/>
<target xsi:type="ColoredConsole" name="console_vacancy_info" layout="________________________________________________________________________________${newline}PROCCESSING VACANCY${newline}http://rabota.ua/company0/vacancy${event-context:item=VacancyID}${newline}Name: ${event-context:item=VacancyName}${newline}RubricIds: ${event-context:item=RubricIDs}${newline}Regions: ${event-context:item=Cities}${newline}"/>
<target xsi:type="ColoredConsole" name="console_post_data_info" layout="POST DATA${newline}Category: ${event-context:item=job_category}${newline}GEO: ${event-context:item=job_country} / ${event-context:item=job_region} / ${event-context:item=job_city}${newline}"/>
```

## Rules

```xml
<logger name="*" levels="Trace" writeTo="unpublish">
  <filters>
    <when condition="not equals('${message}','Upublish data generated')" action="Ignore" />
  </filters>
</logger>

<logger name="*" minlevel="Trace" maxlevel="Fatal" writeTo="console_default">
  <filters>
    <when condition="contains('${message}','Proccessing vacancy') and level==LogLevel.Trace" action="Ignore" />
    <when condition="contains('${message}','Post data for') and level==LogLevel.Trace" action="Ignore" />
  </filters>
</logger>
<logger name="*" levels="Trace" writeTo="console_vacancy_info">
  <filters>
    <when condition="not contains('${message}','Proccessing vacancy')" action="Ignore" />
  </filters>
</logger>
<logger name="*" levels="Trace" writeTo="console_post_data_info">
  <filters>
    <when condition="not contains('${message}','Post data for')" action="Ignore" />
  </filters>
</logger>
```

The default console ignores only the two special Trace patterns. The CSV event also reaches the default console. The misspellings `Upublish` and `Proccessing` are the original filter keys. Changing just the message breaks routing. A stable event property is a better choice when wording changes frequently.
