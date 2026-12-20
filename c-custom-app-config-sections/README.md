# Compare four ways to read App.config in C#

I tried four configuration shapes in a .NET Framework console application. Reference `System.Configuration` and put `configSections` first inside `configuration`. The section declaration determines the type returned by `ConfigurationManager.GetSection`.

| Section | Shape | Read as |
| --- | --- | --- |
| `appSettings` | Built-in key/value pairs | `ConfigurationManager.AppSettings` |
| `auth` | Attributes on one element | `IDictionary` |
| `FavoriteUrls` | Named entries | `NameValueCollection` |
| `StartupFolders` | Nested collection with a required key | `StartupFoldersConfigSection` |

The folder collection uses `folderType` as its key. The section registration includes both the full class name and assembly name. Update both if you move the class. I removed password output from the original console test.

**Code:**

```csharp
using System;
using System.Collections.Generic;
using System.Linq;
using System.Text;
using System.Configuration;
using System.Collections.Specialized;
using System.Collections;

namespace custom_app_config
{
    class Program
    {
        static void Main(string[] args)
        {
            //appSettings
            string appsettings_login = ConfigurationManager.AppSettings.Get("login");
            Console.WriteLine("appSettings/login: " + appsettings_login);
            Console.WriteLine();

            //one tag section
            IDictionary oneTag = (IDictionary)ConfigurationManager.GetSection("auth");
            string auth_login = (string)oneTag["login"];
            Console.WriteLine("auth/login: " + auth_login);
            Console.WriteLine();

            //name value collection section (the same as appSettings)
            NameValueCollection faurls = (NameValueCollection)ConfigurationManager.GetSection("FavoriteUrls");
            foreach (string key in faurls.AllKeys)
            {
                Console.WriteLine("FavoriteUrls/" + key + ": " + faurls[key]);
            }
            Console.WriteLine();

            //custom section
            StartupFoldersConfigSection section = (StartupFoldersConfigSection)ConfigurationManager.GetSection("StartupFolders");
            foreach (FolderElement item in section.FolderItems)
            {
                Console.WriteLine("StartupFolders/Folders/" + item.FolderType + ": " + item.Path);
            }
            Console.WriteLine();

            Console.ReadKey();
        }
    }

    public class StartupFoldersConfigSection : ConfigurationSection
    {
        [ConfigurationProperty("Folders")]
        public FoldersCollection FolderItems
        {
            get { return ((FoldersCollection)(base["Folders"])); }
        }
    }

    [ConfigurationCollection(typeof(FolderElement))]
    public class FoldersCollection : ConfigurationElementCollection
    {
        protected override ConfigurationElement CreateNewElement()
        {
            return new FolderElement();
        }
        protected override object GetElementKey(ConfigurationElement element)
        {
            return ((FolderElement)(element)).FolderType;
        }
        public FolderElement this[int idx]
        {
            get { return (FolderElement)BaseGet(idx); }
        }
    }

    public class FolderElement : ConfigurationElement
    {
        [ConfigurationProperty("folderType", DefaultValue = "", IsKey = true, IsRequired = true)]
        public string FolderType
        {
            get { return ((string)(base["folderType"])); }
            set { base["folderType"] = value; }
        }

        [ConfigurationProperty("path", DefaultValue = "", IsKey = false, IsRequired = false)]
        public string Path
        {
            get { return ((string)(base["path"])); }
            set { base["path"] = value; }
        }
    }
}
```

**App.config:**

```xml
<?xml version="1.0" encoding="utf-8" ?>
<configuration>
    <configSections>
    <!-- one tag config section with attributes -->
    <section name="auth" type="System.Configuration.SingleTagSectionHandler" />
    <!-- the same as appSettings -->
    <section name="FavoriteUrls" type="System.Configuration.NameValueSectionHandler" />
    <!-- custom section -->
    <section name="StartupFolders" type="custom_app_config.StartupFoldersConfigSection, custom_app_config"/>
    </configSections>

    <appSettings>
    <add key="login" value="admin"/>
    </appSettings>

    <auth login="admin" />

    <FavoriteUrls>
    <add key="Microsoft" value="http://www.microsoft.com/" />
    <add key="DotNetSpider" value="http://www.DotNetSpider.com/" />
    <add key="AsianSpider" value="http://www.AsianSpider.com/" />
    </FavoriteUrls>

    <StartupFolders>
    <Folders>
        <add folderType="A" path="c:\foo" />
        <add folderType="B" path="C:\foo1" />
    </Folders>
    </StartupFolders>

</configuration>
```
