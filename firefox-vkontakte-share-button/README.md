# Firefox vkontakte share button

Необходимо добавить новую закладку с слеудющим кодом:

```js
javascript: (function () {
  window.open('http://vkontakte.ru/share.php?url=' + window.location, '', 'width=500,height=500')
})()
```
