# Query Microsoft Dynamics CRM through the 2006 SOAP web services

The important step for my WinForms client was generating proxies from the organization’s WSDL. A generic service description didn’t tell Visual Studio about our custom account field `new_notebookid`.

## Generate the references

On the old server I used these paths under the CRM host, substituting the organization’s unique name.

```text
/mscrmservices/2006/crmservice.asmx?WSDL&uniquename=COMPANYNAME
/mscrmservices/2006/metadataservice.asmx?WSDL&uniquename=COMPANYNAME
/sdk/list.aspx
```

The first service queried records, the second described entities and attributes, and the last page listed entities. In WinForms I saved the WSDL XML and selected **Add Web Reference**. In the ASP.NET project the same dialog was under **Add Service Reference → Advanced → Add Web Reference**.

![Visual Studio web reference dialog](111.png)

## Accounts created in the last day

The original metadata call used `RetrieveEntityMetadata("organization", EntityFlags.All)`. To inspect the fields in this query, look up `account` instead. With an authenticated `CrmService` proxy named `s`, the record request used the generated types below.

```csharp
var query = new QueryExpression();
query.EntityName = EntityName.account.ToString();
query.ColumnSet = new ColumnSet {
    Attributes = new[] { "accountid", "name", "new_notebookid", "createdon" }
};
query.Criteria = new FilterExpression {
    FilterOperator = LogicalOperator.And,
    Conditions = new[] {
        new ConditionExpression {
            AttributeName = "createdon",
            Operator = ConditionOperator.LastXDays,
            Values = new object[] { 1 }
        }
    }
};
var request = new RetrieveMultipleRequest { Query = query };
var response = (RetrieveMultipleResponse)s.Execute(request);
foreach (account a in response.BusinessEntityCollection.BusinessEntities)
    Console.WriteLine("{0} {1}", a.new_notebookid, a.name);
```

![Retrieved CRM accounts in the WinForms grid](22.png)

I also tried `new AllColumns()`. An explicit list kept the payload small. To include an account owner’s name, the FetchXML version joined `systemuser.systemuserid` to `account.ownerid`. That inner join omits team-owned accounts.

## Join activities to accounts

The next query returned up to five activities from the last three days with the recorded status filter. `activitypointer` covers several activity types. Add a type filter if only tasks should be counted.

```xml
<fetch mapping="logical" count="5">
  <entity name="activitypointer">
    <attribute name="subject" />
    <filter type="and">
      <condition attribute="createdon" operator="last-x-days" value="3" />
      <condition attribute="statuscode" operator="eq" value="1" />
    </filter>
    <link-entity name="account" from="accountid" to="regardingobjectid">
      <attribute name="name" />
      <attribute name="new_notebookid" />
    </link-entity>
  </entity>
</fetch>
```

![Activities with fields from the related account](23.png)

For a count I used `aggregate="true"` on `fetch`, selected `activityid` with `aggregate="count"` and alias `activitypointer_count`, and filtered the linked account on `new_notebookid = 99`. Leave ordinary ungrouped attributes out of an aggregate query.

![Activity count for a linked account](31.png)

## Read more than one page

My installation returned at most 5,000 ordinary records per page. I started at `page="1"`, passed the XML to `s.Fetch` and loaded the result into a `DataSet` using `ReadXml`. The response’s `resultset` carried `morerecords`. I merged the rows and incremented the page until that flag was `0`.

The original binding assumed `Tables[1]` always contained rows. Inspect the result shape first, especially on an empty page. For repeatable pagination use a stable order with a unique key and pass through the paging cookie when the service provides one. The proxy and organization-specific schema aren’t included.
