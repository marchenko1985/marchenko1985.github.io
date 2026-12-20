# Give NetBeans a PHP type hint inside a foreach loop

NetBeans couldn’t infer the type of each entry in this Zend view. The first `@var` comment identifies the view. The second goes immediately inside the loop so the editor can suggest `Application_Model_Rtest` methods such as `get_url()`. Neither comment checks the runtime type.

```php
<?php /* @var $this Zend_View */?>
<h3>List</h3>

<ol>
<?php foreach($this->entries as $entry): /* @var $entry Application_Model_Rtest */?>
    <li>
        <?php echo $this->escape($entry->get_url())?>
    </li>
<?php endforeach?>
</ol>
```
