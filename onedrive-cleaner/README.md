# Review generated project folders in a OneDrive backup

My project backups included dependencies and build output. I wanted to see which archived projects contained `node_modules`, `bin` or `obj` without opening each directory.

Save the [local preview](index.html.txt) as `index.html` and open it in a browser. Select saved Microsoft Graph directory listings in JSON format. Each file should have a `value` array of drive items. Supply every page and nested listing you want to check. The preview reads only those files and displays the parent path, matching name and **child** ID.

The original cleaner bypassed confirmation and passed the parent ID to the delete function. That could remove the entire project. I replaced it with a read-only report. Even an exact match needs review. For example, `.git` could contain the only copy of local commits and `bin` might hold hand-written scripts.
