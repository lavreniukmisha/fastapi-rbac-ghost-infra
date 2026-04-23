"""Add user role enum

Revision ID: a1b2c3d4e5f6
Revises: fe56fa70289e
Create Date: 2026-04-23 00:00:00.000000

"""
import sqlalchemy as sa
from alembic import op

revision = "a1b2c3d4e5f6"
down_revision = "fe56fa70289e"
branch_labels = None
depends_on = None

userrole_enum = sa.Enum("admin", "manager", "member", name="userrole")


def upgrade():
    userrole_enum.create(op.get_bind(), checkfirst=True)

    op.add_column(
        "user",
        sa.Column(
            "role",
            userrole_enum,
            nullable=False,
            server_default="member",
        ),
    )

    op.execute(
        "UPDATE \"user\" SET role = 'admin' WHERE is_superuser = true"
    )
    op.execute(
        "UPDATE \"user\" SET role = 'member' WHERE is_superuser = false"
    )

    op.execute(
        "UPDATE \"user\" SET is_superuser = (role = 'admin')"
    )


def downgrade():
    op.drop_column("user", "role")
    userrole_enum.drop(op.get_bind(), checkfirst=True)
