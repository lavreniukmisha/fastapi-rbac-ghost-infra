from fastapi import APIRouter
from sqlmodel import func, select

from app.api.deps import RequireManagerOrAdmin, SessionDep
from app.models import Item, User

router = APIRouter(prefix="/metrics", tags=["metrics"])


@router.get("/", dependencies=[RequireManagerOrAdmin])
def get_metrics(session: SessionDep) -> dict:
    users_count = session.exec(select(func.count()).select_from(User)).one()
    items_count = session.exec(select(func.count()).select_from(Item)).one()
    return {"users_count": users_count, "items_count": items_count}
