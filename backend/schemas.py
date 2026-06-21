from pydantic import BaseModel, EmailStr
from datetime import datetime


class UserCreate(BaseModel):
    email: EmailStr
    password: str


class Token(BaseModel):
    access_token: str
    token_type: str = "bearer"


class VaultItemIn(BaseModel):
    item_id: str
    encrypted_data: str
    updated_at: datetime


class VaultItemOut(BaseModel):
    item_id: str
    encrypted_data: str
    updated_at: datetime

    model_config = {"from_attributes": True}


class MessageOut(BaseModel):
    message: str
