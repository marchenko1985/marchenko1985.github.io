# Follow a login through Zend_Auth in Zend Framework 1

My original example used an email address as the primary key of a MySQL `credential` table. `UserController::loginAction` validated a `Zend_Form` and passed an adapter to `Zend_Auth`. The distinction I wanted to remember was where the identity survived the next request.

## Login

After a valid POST, authenticate through the singleton. The adapter below stands for a configured `Zend_Auth_Adapter_Interface` implementation that returns the email as its identity.

```php
$auth = Zend_Auth::getInstance();
$result = $auth->authenticate($adapter);
if ($result->isValid()) {
    Zend_Session::regenerateId();
    $this->_helper->redirector('index', 'index');
} else {
    $this->view->error = 'Login failed';
}
```

The original database adapter compared passwords directly, then I tried a SQL hash expression. Neither belongs in a new implementation. Look up the account by email and use `password_verify` against a hash created with `password_hash` in the adapter. Only normalize the email. Trimming the password changes what the user entered.

For the old `Zend_Db_Table` model I set `protected $_sequence = false;` because the application supplied the email key. That setting belongs to the table model and is independent of authentication.

## The next request

By default `Zend_Auth` stores a successful identity in the session. `preDispatch` redirected signed-in users away from the login form, with an exception for logout. The index action read the identity from the same storage.

```php
$auth = Zend_Auth::getInstance();
$this->view->email = $auth->hasIdentity() ? $auth->getIdentity() : null;
```

Escape the email in the view.

```php
<?php if ($this->email !== null): ?>
    Welcome, <?php echo $this->escape($this->email); ?>
<?php else: ?>
    <a href="/user/login">Login</a>
<?php endif; ?>
```

The logout action calls `Zend_Auth::getInstance()->clearIdentity()`. Use a CSRF-protected POST for logout. Clearing the identity leaves other session data alone.

[Login and Authentication with Zend Framework](http://weierophinney.net/matthew/archives/165-Login-and-Authentication-with-Zend-Framework.html) · [Original database adapter manual](http://framework.zend.com/manual/en/zend.auth.adapter.dbtable.html)
