# Calculate order totals with Drupal CCK Multigroup and Computed Field

The product reference and quantity belong to the same order line. [CCK](https://www.drupal.org/project/cck) Multigroup gave both fields the same array index (`delta`). Using index zero for the quantity would price every line with the first line’s quantity.

## Product and order fields

A product has one required price. I used the development version of Multigroup and [Computed Field](https://www.drupal.org/project/computed_field).

![Product price configuration, step 1](118.png)

![Product price configuration, step 2](119.png)

![Product price configuration, step 3](29.png)

An order has a repeating group of product references and quantities, plus one computed total.

![Order fields, step 4](34.png)

![Order fields, step 5](43.png)

![Order fields, step 6](53.png)

![Order fields, step 7](62.png)

```php
$total_price = 0;
foreach($node->field_order_product as $k => $v) {
  $product = node_load($node->field_order_product[$k]['nid']);
  $product_price = $product->field_product_price[0]['value'];
  $amount = $node->field_order_product_amount[$k]['value'];

  $total_price += $product_price * $amount;
}

$node_field[0]['value'] = $total_price;
```

## Apply a discount per line

Add a discount percentage and computed line price inside the group. Calculate these before the order total. Two units at 50 with a 10% discount contribute 90.

![Discount and computed price, step 8](82.png)

![Discount and computed price, step 9](92.png)

![Discount and computed price, step 10](93.png)

```php
foreach (array_keys($node->field_order_product) as $delta) {
  $product = node_load($node->field_order_product[$delta]['nid']);
  $product_price = $product->field_product_price[0]['value'];
  $amount = $node->field_order_product_amount[$delta]['value'];
  $discount = $node->field_discount[$delta]['value'];
  $node_field[$delta]['value'] = ($product_price * $amount) * ((100 - $discount) / 100);
}
```

Sum the discounted prices once outside the group.

```php
$total_price = 0;
foreach($node->field_order_product_price as $order_product_price) {
  $total_price += $order_product_price['value'];
}

$node_field[0]['value'] = $total_price;
```

These [Computed Field snippets](https://www.drupal.org/node/149228) assume valid references and complete rows. Recomputing loads the current product price. For a historical invoice, save the agreed unit price on each line.
