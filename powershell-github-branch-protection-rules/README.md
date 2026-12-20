# Audit default branch protection across private GitHub repositories

My minimum requirement was to prevent deletion of the default branch. The original PowerShell script also enforced reviews, code owner approval, status checks and a ban on force pushes. Those were team-specific choices. Start by reading the rules.

```powershell
$query = @"
query GetPrivateRepositoryProtectionRules(`$after: String) {
  organization(login:"example-org") {
    repositories(first:100, privacy: PRIVATE, after: `$after) {
      pageInfo {
        endCursor
        hasNextPage
      }
      nodes {
        name
        id
        defaultBranchRef {
          name
        }
        branchProtectionRules(first:100) {
          pageInfo { hasNextPage endCursor }
          nodes {
            id
            pattern
            allowsDeletions
            allowsForcePushes
            requiredApprovingReviewCount
            requiresApprovingReviews
            requiresCodeOwnerReviews
            requiresStatusChecks
          }
        }
      }
    }
  }
}
"@
```

Send the query to the GitHub GraphQL API with `after` initially null. Follow `repositories.pageInfo.endCursor` while `hasNextPage` is true. The nested rules have their own cursor. My first implementation fetched just ten rules per repository and could miss one.

Skip repositories without a default branch. Compare exact branch names, wildcard patterns and applicable rulesets before proposing a new rule. A missing exact match does not prove the branch is unprotected. Also avoid replacing a stronger review count with a minimum of one. Check GraphQL `errors` even on HTTP 200.
