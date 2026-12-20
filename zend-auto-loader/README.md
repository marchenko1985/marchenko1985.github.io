# Loading application classes and choosing a layout in Zend Framework 1

PHP must find `Zend/Loader/Autoloader.php` before Zend can register its own autoloader. Add the directory **containing** `Zend` to the include path. In my XAMPP setup that parent was already on the path as `C:\xampp\php\PEAR`.

```php
set_include_path(implode(PATH_SEPARATOR, array(
    realpath(APPLICATION_PATH . '/../library'),
    get_include_path(),
)));

require_once 'Zend/Loader/Autoloader.php';
$autoloader = Zend_Loader_Autoloader::getInstance();
$autoloader->registerNamespace('Application_');
```

The prefix `Application_` lets the loader map `Application_Model_Actor` to `Application/Model/Actor.php` under a configured library root. This is Zend Framework 1's underscore convention.

## Selecting the layout by module

For separate `admin` and `default` modules, put their controllers and views under `application/modules/admin` and `application/modules/default`. Register the plugin prefix and layout directory in `application.ini`.

```ini
resources.frontController.moduleDirectory = APPLICATION_PATH "/modules"
autoloaderNamespaces.zc = "ZC_"
resources.layout.layoutPath = APPLICATION_PATH "/layouts"
resources.layout.layout = "default"
resources.frontController.plugins.LayoutPicker = "ZC_Controller_Plugin_LayoutPicker"
```

Save the class in `library/ZC/Controller/Plugin/LayoutPicker.php`. The original example registered `ZC_` but declared `ZF_`, which prevented the loader from finding the class.

```php
class ZC_Controller_Plugin_LayoutPicker extends Zend_Controller_Plugin_Abstract
{
    public function preDispatch(Zend_Controller_Request_Abstract $request)
    {
        $layout = $request->getModuleName() === 'admin' ? 'admin' : 'default';
        Zend_Layout::getMvcInstance()->setLayout($layout);
    }
}
```

This selects either `application/layouts/admin.phtml` or `application/layouts/default.phtml`. Unknown modules use the default layout.
