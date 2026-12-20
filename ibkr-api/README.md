# Interactive Brokers API

Short note of how to get up and running IBRK API

## Prerequisites

[Full example `init.sh`](init.sh)

Notes:

- technically all we need from gateway - jar files
- also we may want to swap self generated certificates with something trusted, but some how it did not worked out
- idea behind the script was to have cleaned up version, leaving it here as is for future
- html file is replaced with customized demo


## Starting gateway

`start.sh`

```bash
#!/usr/bin/env bash

export JAVA_HOME=./java/Contents/Home

./bin/run.sh ./root/conf.yaml
```

Notes:

- under the hood we are starting `java -jar gateway.jar`
- it will start an server on port 5000 with self signed cert
- any request sent to server will be proxied to ibkr under the hood preserving cookies
- request to home page will serve `https://api.ibkr.com/sso/Login?forwardTo=22&RL=1&ip2loc=US`
- safari does not recognize login response and downloads it, but after login `https://localhost:5000/demo/` should work

## Sample web page

![Sample web page](image.png)

Attaching an sample web page with examples of how to:

- get current positions
- subscribe to "realtime" updates

[Full example `index.html`](index.html.txt)

Notes:

- even so changes are streamed they are approx 15min delayed

## Cleanup

`clean.sh`

```bash
#!/usr/bin/env bash

rm -rf .vertx jars java bin build dist doc logs root || true
```

## How it works

- We are starting proxy that will serve any request from api.ibkr.com preserving cookies
- Homepage is served from `https://api.ibkr.com/sso/Login?forwardTo=22&RL=1&ip2loc=US`
- After login cookies are saved
- Subsequent requests like `https://localhost:5000/v1/api/iserver/auth/status` or `https://localhost:5000/v1/api/iserver/accounts` will be proxied to api.ibkr.com with saved cookies

Really good alternative approach to understand is to create your own app with electron

## Creating custom Interactive Brokers Client

Following [quick start](https://www.electronjs.org/docs/latest/tutorial/quick-start)

```bash
mkdir ib
cd ib
npm init -y -f
npm install -D electron
```

Here is the `main.js`:

`main.js`

```javascript
// main.js

// Modules to control application life and create native browser window
const { app, BrowserWindow } = require('electron')
const path = require('node:path')

const createWindow = () => {
  // Create the browser window.
  const mainWindow = new BrowserWindow({
    width: 1248,
    height: 768,
    webPreferences: {
      preload: path.join(__dirname, 'preload.js')
    }
  })

  // and load the index.html of the app.
  // mainWindow.loadFile('index.html') // instead of loading local file we are going to serve api.ibrk.com directly
  // mainWindow.loadURL('https://api.ibkr.com/sso/Login') // note that we need following query string parameters taken from gateway
  mainWindow.loadURL('https://api.ibkr.com/sso/Login?forwardTo=22&RL=1&ip2loc=US')

  // Open the DevTools.
  // mainWindow.webContents.openDevTools()
}

// This method will be called when Electron has finished
// initialization and is ready to create browser windows.
// Some APIs can only be used after this event occurs.
app.whenReady().then(() => {
  createWindow()

  app.on('activate', () => {
    // On macOS it's common to re-create a window in the app when the
    // dock icon is clicked and there are no other windows open.
    if (BrowserWindow.getAllWindows().length === 0) createWindow()
  })
})

// Quit when all windows are closed, except on macOS. There, it's common
// for applications and their menu bar to stay active until the user quits
// explicitly with Cmd + Q.
app.on('window-all-closed', () => {
  if (process.platform !== 'darwin') app.quit()
})

// In this file you can include the rest of your app's specific main process
// code. You can also put them in separate files and require them here.
```

it is almost the same as in quick start guide except we are serving api.ibkr.com instead of local file

Our `preload.js` looks like this:

`preload.js`

```javascript
// preload.js

// All the Node.js APIs are available in the preload process.
// It has the same sandbox as a Chrome extension.
window.addEventListener('DOMContentLoaded', () => {
  // const replaceText = (selector, text) => {
  //   const element = document.getElementById(selector)
  //   if (element) element.innerText = text
  // }

  // for (const dependency of ['chrome', 'node', 'electron']) {
  //   replaceText(`${dependency}-version`, process.versions[dependency])
  // }

  if (window.location.toString().startsWith('https://api.ibkr.com/sso/Login')) {
    document.querySelectorAll('.download-text, footer, .xyz-sso-login-header, p.text-end.link-password, .xyzblock-username-submit > .text-center').forEach(el => el.parentNode.removeChild(el))
  }
  else if(window.location.toString().startsWith('https://ndcdyn.interactivebrokers.com/Universal/servlet/AccountAccess.AuthenticateSSO')) {
    console.log('REDIRECT')
    window.location = 'https://api.ibkr.com/'
  } else if (window.location.toString() === 'https://api.ibkr.com/') {
    window.title = 'IBKR'
    fetch('https://api.ibkr.com/v1/api/portfolio/accounts').then(r => r.json()).then(data => {
        document.body.innerHTML += '<h1>' + data?.shift()?.accountId + '</h1>'
      })

    fetch('https://api.ibkr.com/v1/api/portfolio/accounts')
        .then(r => r.json())
        .then(a => fetch(`https://api.ibkr.com/v1/api/portfolio/${a[0].accountId}/positions/0`))
        .then(r => r.json())
        .then(positions => {
          document.body.innerHTML += '<table cellpadding="5" cellspacing="0" border="1"><tr><td>ticker</td><td>avgprice</td><td>mrkprice</td><td>pnl</td></tr>' + positions.map(({ticker, avgPrice, mktPrice, unrealizedPnl}) => `<tr><td>${ticker}</td><td>${avgPrice.toFixed(2)}</td><td>${mktPrice.toFixed(2)}</td><td style="color:${unrealizedPnl > 0 ? 'green' : 'red'}">${unrealizedPnl.toFixed(2)}</td></tr>`).join('') + '</table>'
        })

  } else {
    console.log('OTHER', window.location.toString())
  }
})
```

Think of this - this script will be injected and run on each page load, aka the same way if it was an browser extension

And because we are serving api.ibkr.com we will have all wanted cookies already

So after login we are opening home page which is empty by default and drawing everything we want there

Our `package.json` so far looks like this:

`package.json`

```json
{
  "name": "ibkr-api",
  "version": "1.0.0",
  "private": true,
  "main": "main.js",
  "scripts": {
    "start": "electron-forge start",
    "package": "electron-forge package",
    "make": "electron-forge make"
  },
  "devDependencies": {
    "@electron-forge/cli": "^6.4.2",
    "@electron-forge/maker-deb": "^6.4.2",
    "@electron-forge/maker-rpm": "^6.4.2",
    "@electron-forge/maker-squirrel": "^6.4.2",
    "@electron-forge/maker-zip": "^6.4.2",
    "@electron-forge/plugin-auto-unpack-natives": "^6.4.2",
    "electron": "^27.0.0"
  },
  "dependencies": {
    "electron-squirrel-startup": "^1.0.0"
  }
}
```

So we can run it like so:

```bash
npm start
```

![start screen](image-1.png)

and after successfull login list of our positions will be drawn 💪

<video src="ibapi.mp4" />

To publish it

```bash
npm install -D @electron-forge/cli
npx electron-forge import
npm run make
```

And your binary will be here `out/ibkr-api-darwin-arm64/ibkr-api`

For custom icon I have added following:

```js
module.exports = {
  packagerConfig: {
    asar: true,
    icon: 'images/icon' // no file extension required
  },
  // ...
}
```

Here is how it looks like:

<video src="ib3.mp4" />

Techinically similar approach may be used in SwiftUI which will be probably an next milestone
