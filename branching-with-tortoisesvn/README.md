# Branching with TortoiseSVN

## Flow

- Create a new branch
- Switch your local working copy to the new branch
- Develop in the branch (commit changes, etc.)
- Merge changes from trunk into your branch
- Merge changes from branch into trunk
- Delete the branch

Original article: http://stevesmithblog.com/blog/simple-branching-and-merging-with-svn/

## Create a new branch

![screenshot](image001.png)

![screenshot](image002.png)

**From WC at URL** – will be path where you make previous step

**To URL** – path where branch will be created (usual: branches/YOUR_BRANCH_NAME)

![screenshot](image003.png)

## Switch Local Working Copy to New Branch

![screenshot](image004.png)

![screenshot](image005.png)

## Develop in the Branch

As usual

## Merge Changes from Trunk into your Branch

Instead **SVN Update** command use Merge

![screenshot](image006.png)

![screenshot](image007.png)

**URL to merge from** – will probably be trunk, leave all other blank

![screenshot](image008.png)

Default settings in most cases will match your needs

![screenshot](image009.png)

It there is conflicts, you will see something like this:

![screenshot](image010.png)

## Merge Your Branch Back Into Trunk

![screenshot](image011.png)

![screenshot](image012.png)

![screenshot](image013.png)

![screenshot](image014.png)

You’ll see this if you have not committed changes is your branch

![screenshot](image015.png)

Noticed, that in new versions of SVN, **first** you need to **switch back to trunk**, then make **reintegrate branch**, and in **from url** put **url to branch** that u want to reintegrate.

## Delete the Branch

![screenshot](image016.png)

![screenshot](image017.png)

![screenshot](image018.png)

You can easily restore any deleted branch
