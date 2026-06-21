from fastapi import FastAPI
from fastapi.middleware.cors import CORSMiddleware

from database import Base, engine
from routes import router

# Create tables on startup (for production use Alembic migrations instead)
Base.metadata.create_all(bind=engine)

app = FastAPI(
    title="Password Manager Sync API",
    description="Stores only client-side AES-256-GCM encrypted vault blobs.",
    version="1.0.0",
)

app.add_middleware(
    CORSMiddleware,
    allow_origins=["*"],
    allow_methods=["*"],
    allow_headers=["*"],
)

app.include_router(router)
