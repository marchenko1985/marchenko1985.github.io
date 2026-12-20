# Exchange a GitHub App JWT for an installation access token

A GitHub App authenticates as itself first. To work on a repository it normally needs an installation token scoped to that installation. I compared Python, JavaScript, C# and PowerShell while working on check runs. Python with PyJWT, cryptography and requests was the shortest reference.

```python
import os
import time
from pathlib import Path
import jwt
import requests

now = int(time.time())
key = Path(os.environ['GITHUB_APP_KEY_FILE']).read_bytes()
app_jwt = jwt.encode({
    'iat': now - 60,
    'exp': now + 540,
    'iss': os.environ['GITHUB_APP_CLIENT_ID']
}, key, algorithm='RS256')
installation = int(os.environ['INSTALLATION_ID'])
response = requests.post(
    f'https://api.github.com/app/installations/{installation}/access_tokens',
    headers={'Authorization': 'Bearer ' + app_jwt, 'Accept': 'application/vnd.github+json'},
    timeout=15
)
response.raise_for_status()
installation_token = response.json()['token']
```

Use the app client ID for `iss`. GitHub also accepts the App ID. The installation ID identifies a separate installation under an account or organization. Send the resulting installation token as a bearer credential for authorized repository operations. Check the returned `expires_at` before reuse. Avoid printing either token.

The original ports were useful for diagnosing differences. Timestamps are Unix seconds. In Node use RS256 with the app PEM. In C# and PowerShell use RSA SHA-256 with PKCS#1 v1.5 signature padding for RS256. A JWT library handles unpadded Base64url encoding. If the exchange fails, check the machine clock, matching app key and installation first. For a successful exchange followed by 403, check repository selection and Checks permissions.

[GitHub documentation](https://docs.github.com/en/apps/creating-github-apps/authenticating-with-a-github-app/generating-a-json-web-token-jwt-for-a-github-app) · [Original project settings](dependencies.txt)
