# Map a flat SQL result to nested C# objects with AutoMapper

In the [PersonDto example](Person.cs), one row supplies a full name, coordinates, a skill list and values that need parsing. I mapped latitude and longitude into a single `GeoPoint`. Separate resolvers handled skills, birth date and sex.

```csharp
Mapper.CreateMap<PersonDto, Person>()
    .ForMember(d => d.Location, opt => opt.MapFrom(s =>
        new GeoPoint { Latitude = s.Latitude, Longitude = s.Longitude }));
```

The first and last tokens of a name were only a shortcut for sample data. A single word would populate both fields. Keep the full name unless the source has structured parts.

For the larger résumé query I projected into `ResumeDto` first and then resolved rubrics, subrubrics and keywords. The database returned a flat shape and the mapping step built collections. Keep the [SQL in a separate embedded file](https://stackoverflow.com/questions/7064214/how-do-you-embed-sql-queries-in-c-sharp) when it obscures the mapping.

The example uses AutoMapper’s old static configuration API. I omitted the internal résumé query.
