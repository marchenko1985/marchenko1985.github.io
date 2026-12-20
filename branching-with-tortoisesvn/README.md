# Merge a feature branch back into trunk with TortoiseSVN

**Switch** changes which branch your working copy follows. **Update** pulls changes from that branch. **Merge** applies changes from another line of development to the current working copy. Always check the working copy URL before merging.

## Create the branch

Start with a clean, up-to-date trunk. In **Branch/Tag**, check **From WC at URL** and enter a new repository path such as `branches/feature` in **To URL**.

![Create a repository copy, step 1](image001.png)

![Create a repository copy, step 2](image002.png)

![Create a repository copy, step 3](image003.png)

Switch the working copy to the branch, verify the URL and commit feature changes there.

![Switch to the feature branch, step 4](image004.png)

![Switch to the feature branch, step 5](image005.png)

## Bring trunk changes into the branch

Update the branch working copy. Choose **Merge a range of revisions** with trunk as the source. With merge tracking, leaving the range empty picks eligible changes. Resolve conflicts, test and commit the merge including the `svn:mergeinfo` property.

![Merge trunk into the feature branch, step 6](image006.png)

![Merge trunk into the feature branch, step 7](image007.png)

![Merge trunk into the feature branch, step 8](image008.png)

![Merge trunk into the feature branch, step 9](image009.png)

![Merge trunk into the feature branch, step 10](image010.png)

## Return the feature to trunk

Commit any outstanding branch changes. Switch back to trunk and update. This time the **source** is the branch URL. The old dialog called this **Reintegrate a branch**. Subversion 1.8 introduced automatic reintegration for eligible merges. Review the diff and commit the result on trunk.

![Reintegrate into trunk, step 11](image011.png)

![Reintegrate into trunk, step 12](image012.png)

![Reintegrate into trunk, step 13](image013.png)

![Reintegrate into trunk, step 14](image014.png)

![Reintegrate into trunk, step 15](image015.png)

Verify the trunk revision before removing the branch through the repository browser. The branch remains in earlier revisions and can be copied back from one of them.

![Delete a merged branch, step 16](image016.png)

![Delete a merged branch, step 17](image017.png)

![Delete a merged branch, step 18](image018.png)

I followed [Simple branching and merging with SVN](http://stevesmithblog.com/blog/simple-branching-and-merging-with-svn/).
