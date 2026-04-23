from fastapi.testclient import TestClient
from sqlmodel import Session

from app.core.config import settings
from app.models import UserRole
from tests.utils.user import authentication_token_from_role


def test_admin_can_view_metrics(
    client: TestClient, superuser_token_headers: dict[str, str]
) -> None:
    r = client.get(f"{settings.API_V1_STR}/metrics/", headers=superuser_token_headers)
    assert r.status_code == 200
    data = r.json()
    assert "users_count" in data
    assert "items_count" in data


def test_manager_can_view_metrics(client: TestClient, db: Session) -> None:
    headers = authentication_token_from_role(client=client, db=db, role=UserRole.manager)
    r = client.get(f"{settings.API_V1_STR}/metrics/", headers=headers)
    assert r.status_code == 200


def test_member_cannot_view_metrics(client: TestClient, db: Session) -> None:
    headers = authentication_token_from_role(client=client, db=db, role=UserRole.member)
    r = client.get(f"{settings.API_V1_STR}/metrics/", headers=headers)
    assert r.status_code == 403


def test_unauthenticated_cannot_view_metrics(client: TestClient) -> None:
    r = client.get(f"{settings.API_V1_STR}/metrics/")
    assert r.status_code == 401
