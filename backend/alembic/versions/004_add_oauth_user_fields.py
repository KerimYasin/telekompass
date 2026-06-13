"""Add OAuth fields to users table

Revision ID: 004_add_oauth_user_fields
Revises: 003_add_billing_period
Create Date: 2026-05-24 12:00:00.000000
"""

from alembic import op
import sqlalchemy as sa

revision = "004_add_oauth_user_fields"
down_revision = "003_add_billing_period"
branch_labels = None
depends_on = None


def upgrade() -> None:
    op.add_column("users", sa.Column("full_name", sa.String(255), nullable=True))
    op.add_column(
        "users",
        sa.Column("auth_provider", sa.String(20), nullable=False, server_default="email"),
    )
    op.add_column("users", sa.Column("provider_subject", sa.String(255), nullable=True))
    op.alter_column("users", "hashed_password", existing_type=sa.String(255), nullable=True)
    op.create_index("ix_users_provider_subject", "users", ["provider_subject"], unique=True)


def downgrade() -> None:
    op.drop_index("ix_users_provider_subject", table_name="users")
    op.alter_column("users", "hashed_password", existing_type=sa.String(255), nullable=False)
    op.drop_column("users", "provider_subject")
    op.drop_column("users", "auth_provider")
    op.drop_column("users", "full_name")
