# Create a GitHub pull request for a single Markdown edit through REST

I wanted a visitor to propose a correction without having to learn Git. The part I kept mixing up was the SHA. A new branch needs a **commit SHA** and an update to an existing file needs its **blob SHA**.

Start with `/repos/{owner}/{repo}` and use a server-side GitHub App installation with the required contents and pull request permissions. Here is the request sequence for `README.md`.

| Request | What to keep or send |
| --- | --- |
| `GET /git/ref/heads/main` | Save `object.sha` as the base commit |
| `GET /contents/README.md?ref=<base-commit>` | Decode `content` from Base64 and save the file’s `sha` |
| `POST /git/refs` | Send `ref` equal to `refs/heads/edit-42` and the base commit SHA |
| `PUT /contents/README.md` | Send `branch`, `message`, the original blob SHA and the edited UTF-8 file encoded in Base64 |
| `POST /pulls` | Send `head` equal to `edit-42`, `base` equal to `main` and a title |

Reading at the captured commit keeps the base and file versions consistent. Generate a unique branch per proposal and check each response. On a conflict show the current text and preserve the visitor’s draft. Blindly replacing the SHA risks overwriting somebody else’s changes.

Restrict editable paths and sizes on the server. Never expose the app credential to the browser or publish visitor contact details as commit metadata without consent. [GitHub Contents API](https://docs.github.com/en/rest/repos/contents)
