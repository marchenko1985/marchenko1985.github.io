# Add an authenticator app to a Flask login with PyOTP

Why does the phone still produce a valid code in airplane mode? The QR code gives the phone a shared secret during setup. After that, the phone and the server independently calculate a six-digit code for the same 30-second interval. Neither side needs to send a text message.

My 2017 Flask demo had separate routes for enabling the authenticator, serving the QR image and verifying the second factor. Here are the two pieces I'd reuse, reconstructed with PyOTP and qrcode. Install them with `python -m pip install Flask pyotp "qrcode[pil]"`.

## Scan once

```python
from io import BytesIO
from flask import Response
import pyotp
import qrcode

def enrollment_image(secret, account):
    uri = pyotp.TOTP(secret).provisioning_uri(
        name=account, issuer_name="Example Notes"
    )
    image = BytesIO()
    qrcode.make(uri).save(image, format="PNG")
    return Response(image.getvalue(), mimetype="image/png",
                    headers={"Cache-Control": "no-store"})
```

On enrollment, require recent authentication, generate `pyotp.random_base32()` once and store it as a pending secret for that account on the server. Have the protected QR route render that same secret on refresh. If the route generates a fresh one each time, the phone can end up verifying against a different secret from the one the server checks.

Treat the QR image and URI like the secret itself. Keep them out of logs and third-party QR services. Flask's default session cookie is signed but readable. Store only a reference there. Confirm a code from the phone before activating the factor, then stop serving the image.

## What if the code changes while I'm typing?

The original helper checked the current interval and then the previous one. Here's that rule with a single clock reading and an explicit return value for replay protection.

```python
def matching_step(secret, code, now):
    if not (len(code) == 6 and code.isascii() and code.isdigit()):
        return None
    otp = pyotp.TOTP(secret)
    step = int(now) // otp.interval
    for candidate in (step, step - 1):
        if otp.verify(code, for_time=candidate * otp.interval):
            return candidate
    return None
```

Pass Unix seconds from `time.time()` and keep the code as a string so leading zeros survive. If the phone showed a code at 12:00:29 and the form arrived at 12:00:31, the previous step covers it. PyOTP's `valid_window=1` also checks the *next* interval, so it changes the original rule.

After the password check, keep the login pending. Rate-limit attempts. If a step matches, atomically record it only if it is newer than the last accepted step for that enrollment. Finish login only when that update succeeds. Otherwise two concurrent requests could both use the same code. Protect the stored secret with encryption and provide a recovery method before requiring the factor.
