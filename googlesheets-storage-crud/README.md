# Using Google Sheets as main storage for service

From time to time there is need to create some nano services, that will have really small amount of data and/or active users.

For such services one of best ever solutions will be simple things like sqlite or even plain json file.

But what if we need to give a way to modify data for internal users, should we build an admin pages for that?

Here is where Google Sheets may become helpful.

Lets pretend we have an two sheets like this:

![Google Sheet](sheet.png)

[Sample sheet](https://docs.google.com/spreadsheets/d/19sdWNuvlixPtEW3w5KRCosVm0iltpdbTm-o9FET1q-s)

Benefits are:

- users are already familiar with Google Sheets
- we may add some data protection rules
- we may protect sheets and ranges from editing
- there is an rest api

To keep things simple I am going to use service account credentials and nodejs samples taken from [here](https://github.com/googleworkspace/node-samples/tree/main/sheets/snippets)

> Note: there is nothing fancy, just want to have something ready to be copy pasted

[Full example `server.mjs`](server.mjs.txt)

Notes to keep in mind:

- it is just an demo and is not about performance
- for those complaining - think of how Google will handle sheet with quadrillion of records
- by intent things keeped simple and copy pasted

Links:

- [Google Sheets Node.js Snippets](https://github.com/googleworkspace/node-samples/tree/main/sheets/snippets)
- [Method: spreadsheets.values.update](https://developers.google.com/sheets/api/reference/rest/v4/spreadsheets.values/update)

Just in case here is crafted PHP sample

`sample.php`

```php
<?php
require_once 'vendor/autoload.php';

$client = new Google\Client();
// $client->setAuthConfig('/Users/mac/Library/Mobile Documents/com~apple~CloudDocs/Certs/alexandrm.json');
putenv('GOOGLE_APPLICATION_CREDENTIALS=/Users/mac/Library/Mobile Documents/com~apple~CloudDocs/Certs/alexandrm.json');
$client->useApplicationDefaultCredentials();
$client->addScope('https://www.googleapis.com/auth/spreadsheets');

$service = new Google\Service\Sheets($client);
$result = $service->spreadsheets_values->get('19sdWNuvlixPtEW3w5KRCosVm0iltpdbTm-o9FET1q-s', 'products!A:C', ['valueRenderOption'=>'UNFORMATTED_VALUE']);

echo json_encode($result->getValues());
```

[Original dependencies and project settings](dependencies.txt)
