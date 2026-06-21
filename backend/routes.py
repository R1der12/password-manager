from datetime import datetime, timedelta, timezone
from typing import List
import uuid

from fastapi import APIRouter, Depends, HTTPException, status
from fastapi.security import OAuth2PasswordBearer, OAuth2PasswordRequestForm
from jose import JWTError, jwt
from passlib.context import CryptContext
from sqlalchemy.orm import Session

from database import get_db, settings
from models import User, VaultItem
from schemas import MessageOut, Token, UserCreate, VaultItemIn, VaultItemOut

router = APIRouter()

_pwd = CryptContext(schemes=["bcrypt"], deprecated="auto")
_oauth2 = OAuth2PasswordBearer(tokenUrl="/auth/token")


# ── helpers ──────────────────────────────────────────────────────────────────

def _create_token(user_id: str) -> str:
    expire = datetime.now(timezone.utc) + timedelta(
        minutes=settings.ACCESS_TOKEN_EXPIRE_MINUTES
    )
    return jwt.encode(
        {"sub": user_id, "exp": expire},
        settings.SECRET_KEY,
        algorithm=settings.ALGORITHM,
    )


def _current_user(
    token: str = Depends(_oauth2), db: Session = Depends(get_db)
) -> User:
    exc = HTTPException(
        status_code=status.HTTP_401_UNAUTHORIZED,
        detail="Invalid or expired token",
        headers={"WWW-Authenticate": "Bearer"},
    )
    try:
        payload = jwt.decode(
            token, settings.SECRET_KEY, algorithms=[settings.ALGORITHM]
        )
        user_id: str | None = payload.get("sub")
        if user_id is None:
            raise exc
    except JWTError:
        raise exc
    user = db.get(User, user_id)
    if user is None:
        raise exc
    return user


# ── auth ─────────────────────────────────────────────────────────────────────

@router.post(
    "/auth/register",
    response_model=MessageOut,
    status_code=status.HTTP_201_CREATED,
)
def register(body: UserCreate, db: Session = Depends(get_db)):
    if db.query(User).filter(User.email == body.email).first():
        raise HTTPException(
            status_code=status.HTTP_409_CONFLICT,
            detail="Email already registered",
        )
    db.add(
        User(
            id=str(uuid.uuid4()),
            email=body.email,
            hashed_password=_pwd.hash(body.password),
        )
    )
    db.commit()
    return MessageOut(message="User created")


@router.post("/auth/token", response_model=Token)
def login(
    form: OAuth2PasswordRequestForm = Depends(), db: Session = Depends(get_db)
):
    # OAuth2 spec uses 'username'; we accept an email address there
    user = db.query(User).filter(User.email == form.username).first()
    if not user or not _pwd.verify(form.password, user.hashed_password):
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Incorrect email or password",
            headers={"WWW-Authenticate": "Bearer"},
        )
    return Token(access_token=_create_token(user.id))


# ── vault ─────────────────────────────────────────────────────────────────────

@router.get("/vault", response_model=List[VaultItemOut])
def get_vault(user: User = Depends(_current_user), db: Session = Depends(get_db)):
    items = db.query(VaultItem).filter(VaultItem.user_id == user.id).all()
    return [
        VaultItemOut(
            item_id=i.id,
            encrypted_data=i.encrypted_data,
            updated_at=i.updated_at,
        )
        for i in items
    ]


@router.post("/vault", response_model=MessageOut)
def upsert_vault_item(
    body: VaultItemIn,
    user: User = Depends(_current_user),
    db: Session = Depends(get_db),
):
    item = db.query(VaultItem).filter(
        VaultItem.id == body.item_id, VaultItem.user_id == user.id
    ).first()
    if item:
        item.encrypted_data = body.encrypted_data
        item.updated_at = body.updated_at
    else:
        db.add(
            VaultItem(
                id=body.item_id,
                user_id=user.id,
                encrypted_data=body.encrypted_data,
                updated_at=body.updated_at,
            )
        )
    db.commit()
    return MessageOut(message="ok")


@router.delete("/vault/{item_id}", status_code=status.HTTP_204_NO_CONTENT)
def delete_vault_item(
    item_id: str,
    user: User = Depends(_current_user),
    db: Session = Depends(get_db),
):
    item = db.query(VaultItem).filter(
        VaultItem.id == item_id, VaultItem.user_id == user.id
    ).first()
    if not item:
        raise HTTPException(status_code=404, detail="Item not found")
    db.delete(item)
    db.commit()
