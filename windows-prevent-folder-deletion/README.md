# Keep a Windows media directory read-only while allowing edits below it

I wanted users to browse `C:\Media` and edit files in `Music` and `Video` without creating or removing folders at the root. The important distinction in NTFS permissions is where an entry applies.

1. Open advanced security settings on Media. Disable inheritance and convert existing permissions to explicit entries so you can adjust them.
2. Review the Users entries that allow creation and deletion on Media. Keep read and traverse access. Preserve a recovery path for administrators.
3. Configure the children separately. In my setup I disabled inheritance there too and granted the intended group rights to modify content below each directory.

![NTFS inheritance and permission scope, step 1](1.png)

![NTFS inheritance and permission scope, step 2](2.png)

![NTFS inheritance and permission scope, step 3](3.png)

![NTFS inheritance and permission scope, step 4](4.png)

Test with a standard account. Create and remove a file inside Music, then verify that the protected folder cannot be renamed or removed. Check both **Delete** on the folder and **Delete subfolders and files** on its parent. Membership in another group can still grant deletion rights.
