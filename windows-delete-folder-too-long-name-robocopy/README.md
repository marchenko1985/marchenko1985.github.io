# Remove a deeply nested node_modules directory with Robocopy

Windows Explorer reported “The source file name(s) are larger than is supported by the file system.” I used an empty directory as the mirror source. **Mirroring deletes destination entries missing from the source.** Start in the project directory and check the full destination path. Use a new empty source and preview first.

```bat
mkdir empty
dir /a empty
robocopy empty node_modules /MIR /XJ /L
```

If `empty` already existed, stop and choose a fresh directory. After verifying the preview, remove `/L` to apply it. `/XJ` excludes junctions. Check for remaining entries before removing either empty directory with `rmdir`. A Robocopy exit code of 8 or higher indicates a failure.
