# Why I stopped building a Facebook profile to vCard QR app

I wanted to scan a QR code and save a person’s contact details without typing them. The prototype checked `FB.getLoginStatus`, requested access through `FB.login` when needed and filled an editable form from the profile.

The phone number was the field that mattered most. The profile data available to my app didn’t provide it, so I stopped. I didn’t finish connecting the form submission to the QR generator. The [original screenshot link](http://imageshack.us/photo/my-images/13/77970240.png/) is external.

## The part that worked independently

[PHP QR Code](https://phpqrcode.sourceforge.net/) accepts the vCard as a string. This example uses invented contact details and CRLF line endings. The original test also included a photo URI, birthday, nickname and an ICQ field.

```php
require_once 'phpqrcode/qrlib.php';
$card = implode("\r\n", [
    'BEGIN:VCARD',
    'VERSION:3.0',
    'N:Example;Alex;;;',
    'FN:Alex Example',
    'EMAIL;TYPE=INTERNET:alex@example.org',
    'END:VCARD',
    ''
]);
QRcode::png($card, 'test.png');
```

Anyone with the image can read the embedded data. Let the person review the fields first. For free-form input, use a vCard encoder to handle escaping and line folding.
