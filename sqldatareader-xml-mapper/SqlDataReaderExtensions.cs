public static class SqlDataReaderExtensions
{
	private static readonly MemoryCache Cache = MemoryCache.Default;

	public static T Map<T>(this SqlDataReader reader) where T : new()
	{
		var properties = GetProperties(typeof(T));

		var item = new T();

		for (var i = 0; i < reader.FieldCount; i++)
		{
			if (reader.IsDBNull(i)) continue;

			var property = properties[NormalizeKey(reader.GetName(i))].FirstOrDefault();

			if (property == null) continue;

			if (reader.GetFieldType(i) == property.PropertyType)
				property.SetValue(item, reader[i]);
			else if (reader.GetProviderSpecificFieldType(i) == typeof(SqlXml))
				property.SetValue(item, new XmlSerializer(property.PropertyType).Deserialize(reader.GetXmlReader(i)));
		}

		return item;
	}

	private static ILookup<string, PropertyInfo> GetProperties(Type type)
	{
		var cacheKey = $"{nameof(SqlDataReaderExtensions)}.{type.FullName}";
		var result = Cache.Get(cacheKey) as ILookup<string, PropertyInfo>;

		if (result != null) return result;

		result = type.GetProperties(BindingFlags.Public | BindingFlags.Instance).Where(p => p.CanWrite).ToLookup(p => NormalizeKey(p.Name));
		Cache.Add(cacheKey, result, null);

		return result;
	}

	private static string NormalizeKey(string name)
	{
		return name.Replace("_", "").ToLowerInvariant().Trim();
	}
}
