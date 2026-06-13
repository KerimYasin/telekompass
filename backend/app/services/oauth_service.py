import httpx
from jose import jwk, jwt
from jose.exceptions import JWTError

from app.core.config import settings

APPLE_KEYS_URL = "https://appleid.apple.com/auth/keys"
GOOGLE_TOKEN_INFO_URL = "https://oauth2.googleapis.com/tokeninfo"


class OAuthService:
    @staticmethod
    async def verify_google_id_token(id_token: str) -> dict[str, str]:
        async with httpx.AsyncClient(timeout=10.0) as client:
            response = await client.get(
                GOOGLE_TOKEN_INFO_URL,
                params={"id_token": id_token},
            )

        if response.status_code != 200:
            raise ValueError("Geçersiz Google oturum bilgisi")

        payload = response.json()
        email = payload.get("email")
        subject = payload.get("sub")
        if not email or not subject:
            raise ValueError("Google hesabından e-posta alınamadı")

        if settings.google_client_id and payload.get("aud") != settings.google_client_id:
            raise ValueError("Google istemci kimliği doğrulanamadı")

        if payload.get("email_verified") not in (True, "true", "True", "1", 1):
            raise ValueError("Google e-posta adresi doğrulanmamış")

        name = payload.get("name") or email.split("@")[0]
        picture = payload.get("picture")
        return {
            "email": email.lower(),
            "subject": subject,
            "full_name": name,
            "avatar_url": picture,
            "provider": "google",
        }

    @staticmethod
    async def verify_google_access_token(access_token: str) -> dict[str, str]:
        async with httpx.AsyncClient(timeout=10.0) as client:
            response = await client.get(
                "https://www.googleapis.com/oauth2/v3/userinfo",
                headers={"Authorization": f"Bearer {access_token}"},
            )

        if response.status_code != 200:
            raise ValueError("Geçersiz Google oturum bilgisi")

        payload = response.json()
        email = payload.get("email")
        subject = payload.get("sub") or payload.get("id")
        if not email or not subject:
            raise ValueError("Google hesabından e-posta alınamadı")

        if payload.get("verified_email") is False:
            raise ValueError("Google e-posta adresi doğrulanmamış")

        name = payload.get("name") or email.split("@")[0]
        picture = payload.get("picture")
        return {
            "email": email.lower(),
            "subject": str(subject),
            "full_name": name,
            "avatar_url": picture,
            "provider": "google",
        }

    @staticmethod
    def verify_apple_id_token(id_token: str) -> dict[str, str]:
        if not settings.apple_client_id:
            raise ValueError("Apple girişi sunucuda yapılandırılmamış")

        header = jwt.get_unverified_header(id_token)
        kid = header.get("kid")
        if not kid:
            raise ValueError("Geçersiz Apple oturum bilgisi")

        response = httpx.get(APPLE_KEYS_URL, timeout=10.0)
        response.raise_for_status()
        keys = response.json().get("keys", [])

        public_key = None
        for key_data in keys:
            if key_data.get("kid") == kid:
                public_key = jwk.construct(key_data)
                break

        if public_key is None:
            raise ValueError("Apple imza anahtarı bulunamadı")

        try:
            claims = jwt.decode(
                id_token,
                public_key.to_pem().decode("utf-8"),
                algorithms=["RS256"],
                audience=settings.apple_client_id,
                issuer="https://appleid.apple.com",
            )
        except JWTError as exc:
            raise ValueError("Geçersiz Apple oturum bilgisi") from exc

        email = claims.get("email")
        subject = claims.get("sub")
        if not subject:
            raise ValueError("Apple hesabı doğrulanamadı")

        if not email:
            email = f"{subject}@privaterelay.appleid.com"

        return {
            "email": email.lower(),
            "subject": subject,
            "full_name": email.split("@")[0],
            "provider": "apple",
        }
