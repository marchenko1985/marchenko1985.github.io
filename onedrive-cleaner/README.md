# onedrive cleaner

i used to use onedrive for a while

can not site i do like it but i'm fine

the problem: from time to time i'm taking "backups" from ongoing demos to onedrive and because i'm just drag and dropping folders from my desktop to onedrive it floods with all possible unwanted directories (aka .git)

to solve that afterwards i have created small script which traverses all directories in onedrive and removes those which should not live there

here is what i have ended up with:

[Full example `index.html`](index.html.txt)

to run such app we need some kind of server thats why it requires node and express, aka:

`index.js`

```javascript
const express = require('express')

const app = express()

app.use(express.static('.'))

app.listen(3000)
```

[Original dependencies and project settings](dependencies.txt)
