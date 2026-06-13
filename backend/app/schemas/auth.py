from pydantic import BaseModel, EmailStr, model_validator


class TokenResponse(BaseModel):
    access_token: str
    refresh_token: str
    token_type: str = "bearer"


class LoginRequest(BaseModel):
    email: EmailStr
    password: str


class RefreshTokenRequest(BaseModel):
    refresh_token: str


class OAuthTokenRequest(BaseModel):
    id_token: str | None = None
    access_token: str | None = None
    full_name: str | None = None
    avatar_url: str | None = None

    @model_validator(mode="after")
    def require_token(self) -> "OAuthTokenRequest":
        if not self.id_token and not self.access_token:
            raise ValueError("id_token veya access_token gerekli")
        return self
