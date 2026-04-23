from fastapi.testclient import TestClient
from sqlmodel import Session

from app.core.config import settings
from app.models import UserRole
from tests.utils.user import authentication_token_from_role, create_random_user
from tests.utils.utils import random_email, random_lower_string


def test_manager_can_list_users(client: TestClient, db: Session) -> None:
    headers = authentication_token_from_role(client=client, db=db, role=UserRole.manager)
    r = client.get(f"{settings.API_V1_STR}/users/", headers=headers)
    assert r.status_code == 200
    data = r.json()
    assert "data" in data


def test_member_cannot_list_users(client: TestClient, db: Session) -> None:
    headers = authentication_token_from_role(client=client, db=db, role=UserRole.member)
    r = client.get(f"{settings.API_V1_STR}/users/", headers=headers)
    assert r.status_code == 403


def test_manager_cannot_create_user(client: TestClient, db: Session) -> None:
    headers = authentication_token_from_role(client=client, db=db, role=UserRole.manager)
    payload = {
        "email": random_email(),
        "password": random_lower_string(),
    }
    r = client.post(f"{settings.API_V1_STR}/users/", json=payload, headers=headers)
    assert r.status_code == 403


def test_admin_can_create_user(
    client: TestClient, superuser_token_headers: dict[str, str]
) -> None:
    payload = {
        "email": random_email(),
        "password": random_lower_string(),
    }
    r = client.post(
        f"{settings.API_V1_STR}/users/", json=payload, headers=superuser_token_headers
    )
    assert r.status_code == 200


def test_member_can_update_own_profile(client: TestClient, db: Session) -> None:
    headers = authentication_token_from_role(client=client, db=db, role=UserRole.member)
    payload = {"full_name": "Updated Name"}
    r = client.patch(f"{settings.API_V1_STR}/users/me", json=payload, headers=headers)
    assert r.status_code == 200
    assert r.json()["full_name"] == "Updated Name"


def test_member_cannot_update_another_user(
    client: TestClient, db: Session
) -> None:
    member_headers = authentication_token_from_role(
        client=client, db=db, role=UserRole.member
    )
    other_user = create_random_user(db)
    payload = {"full_name": "Hacked Name"}
    r = client.patch(
        f"{settings.API_V1_STR}/users/{other_user.id}",
        json=payload,
        headers=member_headers,
    )
    assert r.status_code == 403
