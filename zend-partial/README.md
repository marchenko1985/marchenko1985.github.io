# Rendering a table with partialLoop in Zend Framework 1

The controller fetches the actor list once. The table partial owns the header and delegates each row to `partialLoop`. Inside the row partial, `$this->first_name` refers to the current actor's field.

The example assumes a configured `file` cache and an `Application_Model_Actor` table. Use a strict cache-miss check so an empty result remains cacheable. Invalidate `ALL_ACTORS` after a write or configure an appropriate lifetime.

**Controller (controllers/IndexController.php)**

```php
class IndexController extends Zend_Controller_Action {

    public function indexAction() {
        $cache = Zend_Controller_Front::getInstance()
                            ->getParam('bootstrap')
                        ->getPluginResource('cachemanager')
                        ->getCacheManager()
                        ->getCache('file');

        $actors = $cache->load('ALL_ACTORS');
        if ($actors === false) {
            $actors_db = new Application_Model_Actor();
            $actors = $actors_db->fetchAll()->toArray();
            $cache->save($actors, 'ALL_ACTORS');
        }

        $this->view->actors = $actors;
    }
}
```

**View (views/scripts/index/index.phtml)**

```php
<?php echo $this->partial('partials/all_actors_table.phtml', array('actors' => $this->actors) )?>
```

**Partial View (views/scripts/partials/all_actors_table.phtml)**

```php
<table>
    <?php echo $this->partial('partials/all_actors_th.phtml')?>
    <?php echo $this->partialLoop('partials/all_actors_tr.phtml', $this->actors)?>
</table>
```

**Partial View (views/scripts/partials/all_actors_th.phtml)**

```html
<tr>
  <th>#</th>
  <th>First name</th>
  <th>Last name</th>
</tr>
```

**Partial View (views/scripts/partials/all_actors_tr.phtml)**

```php
<tr>
    <td><?php echo $this->escape($this->actor_id) ?></td>
    <td><?php echo $this->escape($this->first_name) ?></td>
    <td><?php echo $this->escape($this->last_name) ?></td>
</tr>
```
