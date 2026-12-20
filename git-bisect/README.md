# git bisect

```bash
git bisect start
git bisect bad
git checkout 8660e08
git bisect good
git bisect good
git bisect bad
git bisect bad
git bisect reset

Bisecting: 0 revisions left to test after this (roughly 0 steps)

\[536d01d62446ad796c0ca92e34fbec621ab12670\] RUA-16534 - fix for popup's text at  employer nodepad's vacancies list

git diff -w 536d01d62446ad796c0ca92e34fbec621ab12670..HEAD Rabota2.WebUI\\Controls\\CvWizard\\Step3.ascx

git diff -w 8660e08..HEAD Rabota2.WebUI\\Controls\\CvWizard\\Step3.ascx
```
