# Route CRUD requests through one Slim endpoint

I wanted a common jQuery client for several resources. The Slim route captures an entity name and an optional numeric ID. For example, GET on `/api/users` lists records and GET on `/api/users/7` addresses one user.

![Slim service response, step 1](slim_list.png)

![Slim service response, step 2](slim_auth.png)

```php
$app = new Slim();
$app->map('/api/:entity(/:id)', function($entity, $id = null){
    //TODO: process request
})->via('GET', 'POST', 'PUT', 'DELETE')->conditions(array('id' => '\d+'));
$app->run();
```

The route is a skeleton. Map public entity names to allowed handlers, check authorization and validate both the method and the presence of an ID before dispatching. The shared contract here is an abstract class.

```php
abstract class RestApiInterface extends Singleton {
    protected $db;
    protected $app;
    protected function __construct() {
        $this->db = Database::getInstance();
        $this->app = Slim::getInstance();
    }
    abstract public function all();
    abstract public function one($id);
    abstract public function add($data);
    abstract public function put($id, $data);
    abstract public function del($id);
}
```

## Client

```js
/**
 * Usage examples:
 * var users = $.restInterfaceTo('/slim/api/users');
 * users.all(console.log);
 * users.one(1, console.log);
 * users.add({name: 'Alex', mail: 'alex@example.com', age: 27}, console.log);
 * users.put(3, {name: 'alex', mail: 'alex@gmail.com', age: 23}, console.log);
 * users.del(3, console.log);
 */
(function (window, document, $, undefined) {
  $.extend({
    restInterfaceTo: function (url) {
      if (!url) $.error("URL is required");

      return {
        url: url,
        all: function (success, error) {
          $.ajax({
            type: "GET",
            url: url,
            dataType: "json",
            success: success,
            error: error,
          });
        },
        one: function (id, success, error) {
          $.ajax({
            type: "GET",
            url: url + "/" + id,
            dataType: "json",
            success: success,
            error: error,
          });
        },
        add: function (data, success, error) {
          $.ajax({
            type: "POST",
            contentType: "application/json",
            url: url,
            dataType: "json",
            data: JSON.stringify(data),
            success: success,
            error: error,
          });
        },
        put: function (id, data, success, error) {
          $.ajax({
            type: "PUT",
            contentType: "application/json",
            url: url + "/" + id,
            dataType: "json",
            data: JSON.stringify(data),
            success: success,
            error: error,
          });
        },
        del: function (id, success, error) {
          $.ajax({
            type: "DELETE",
            url: url + "/" + id,
            dataType: "json",
            success: success,
            error: error,
          });
        },
      };
    },
  });
})(window, document, jQuery);
```

[Original service project](https://github.com/mac2000/slim-json-rest-service-example)
