# Restore jQuery.browser for a plugin that predates jQuery 1.9

jQuery 1.9 removed `jQuery.browser`. This compatibility shim ran after jQuery and before plugins that read `jQuery.browser.msie` or `jQuery.browser.version`. I scoped the temporary variables so they no longer overwrite globals.

```js
;(function () {
if (typeof jQuery != 'undefined') {
  jQuery.uaMatch = function (ua) {
    ua = ua.toLowerCase()

    var match =
      /(chrome)[ \/]([\w.]+)/.exec(ua) ||
      /(webkit)[ \/]([\w.]+)/.exec(ua) ||
      /(opera)(?:.*version|)[ \/]([\w.]+)/.exec(ua) ||
      /(msie) ([\w.]+)/.exec(ua) ||
      (ua.indexOf('compatible') < 0 && /(mozilla)(?:.*? rv:([\w.]+)|)/.exec(ua)) ||
      []

    return {
      browser: match[1] || '',
      version: match[2] || '0'
    }
  }

  var matched = jQuery.uaMatch(navigator.userAgent)
  var browser = {}

  if (matched.browser) {
    browser[matched.browser] = true
    browser.version = matched.version
  }

  // Chrome is Webkit, but Webkit is also Safari.
  if (browser.chrome) {
    browser.webkit = true
  } else if (browser.webkit) {
    browser.safari = true
  }

  jQuery.browser = browser
}
})()
```

The regular expressions depend on the order of browser tokens. Try the [archived browser strings](../../../2012/12/user-agents/README.md) to see the overlap. For new code check the feature the plugin needs.
