from sqlalchemy import Column, String, DateTime, ForeignKey, Text
from sqlalchemy.orm import relationship
from datetime import datetime, timezone

from database import Base


class User(Base):
    __tablename__ = "users"

    id = Column(String, primary_key=True)
    email = Column(String, unique=True, index=True, nullable=False)
    hashed_password = Column(String, nullable=False)
    created_at = Column(
        DateTime(timezone=True),
        default=lambda: datetime.now(timezone.utc),
    )

    vault_items = relationship(
        "VaultItem", back_populates="user", cascade="all, delete-orphan"
    )


class VaultItem(Base):
    __tablename__ = "vault_items"

    # UUID supplied by the client — matches PasswordEntry.id in the Flutter app
    id = Column(String, primary_key=True)
    user_id = Column(String, ForeignKey("users.id", ondelete="CASCADE"), nullable=False)
    # Full AES-256-GCM encrypted JSON blob of the PasswordEntry.
    # The server never sees plaintext — all field values are encrypted on-device.
    encrypted_data = Column(Text, nullable=False)
    updated_at = Column(DateTime(timezone=True), nullable=False)

    user = relationship("User", back_populates="vault_items")
