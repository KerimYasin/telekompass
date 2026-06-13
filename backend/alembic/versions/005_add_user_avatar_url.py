"""Add avatar_url to users table

Revision ID: 005_add_user_avatar_url
Revises: 004_add_oauth_user_fields
Create Date: 2026-05-24 18:00:00.000000
"""

from alembic import op
import sqlalchemy as sa

revision = "005_add_user_avatar_url"
down_revision = "004_add_oauth_user_fields"
branch_labels = None
depends_on = None


def upgrade() -> None:
    op.add_column("users", sa.Column("avatar_url", sa.String(512), nullable=True))


def downgrade() -> None:
    op.drop_column("users", "avatar_url")
