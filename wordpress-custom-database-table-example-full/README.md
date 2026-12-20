# Manage a custom WordPress table with WP_List_Table

I used a table of people to connect activation-time schema creation, an admin list and an edit form. The [plugin listing](people.php.txt) keeps the three pieces together.

![People list and edit form, step 1](cte1.png)

![People list and edit form, step 2](cte2.png)

- Start at `custom_table_example_install` for the table schema. The separate version check handles upgrades when activation does not run.
- In `Custom_Table_Example_List_Table::prepare_items`, whitelist sortable columns before applying pagination. The displayed rows and total count must use the same filters.
- In `custom_table_example_persons_form_page_handler`, check the nonce and validate the submitted record before choosing insert or update.

I disabled the original bulk delete because it interpolated request values into SQL. A working replacement needs a capability check, a verified nonce, POST and integer placeholders for the IDs. The remaining 2012 code illustrates the admin flow. Audit output escaping and permissions before reuse.
