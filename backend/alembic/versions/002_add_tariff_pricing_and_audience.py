"""Add target_audience, description to plans; create tariff_prices table

Revision ID: 002_add_tariff_pricing_and_audience
Revises: 001_create_initial_tables
Create Date: 2026-05-01 18:00:00.000000

Değişiklikler:
  - plans tablosuna: description (Text, nullable), target_audience (VARCHAR 20, default='standart') eklendi
  - tariff_prices tablosu oluşturuldu (Dinamik Fiyatlandırma - Mimari B maddesi)
"""

from alembic import op
import sqlalchemy as sa
from sqlalchemy.dialects import postgresql

revision = "002_tariff_pricing"
down_revision = "001_create_initial_tables"
branch_labels = None
depends_on = None


def upgrade() -> None:
    # --- plans tablosuna yeni sütunlar ---
    op.add_column(
        "plans",
        sa.Column("description", sa.Text(), nullable=True),
    )
    op.add_column(
        "plans",
        sa.Column(
            "target_audience",
            sa.String(20),
            nullable=False,
            server_default="standart",
        ),
    )
    op.create_index("ix_plans_target_audience", "plans", ["target_audience"])

    # --- tariff_prices tablosu ---
    op.create_table(
        "tariff_prices",
        sa.Column("id", postgresql.UUID(as_uuid=True), nullable=False),
        sa.Column("plan_id", postgresql.UUID(as_uuid=True), nullable=False),
        sa.Column(
            "is_new_customer",
            sa.Boolean(),
            nullable=False,
            server_default="true",
        ),
        sa.Column(
            "contract_month_range_start",
            sa.Integer(),
            nullable=False,
            server_default="1",
        ),
        sa.Column(
            "contract_month_range_end",
            sa.Integer(),
            nullable=False,
            server_default="12",
        ),
        sa.Column("price", sa.Numeric(10, 2), nullable=False),
        sa.Column(
            "created_at",
            sa.DateTime(timezone=True),
            nullable=False,
            server_default=sa.func.now(),
        ),
        sa.ForeignKeyConstraint(["plan_id"], ["plans.id"], ondelete="CASCADE"),
        sa.PrimaryKeyConstraint("id"),
    )
    op.create_index("ix_tariff_prices_plan_id", "tariff_prices", ["plan_id"])
    op.create_index(
        "ix_tariff_prices_is_new_customer", "tariff_prices", ["is_new_customer"]
    )


def downgrade() -> None:
    op.drop_index("ix_tariff_prices_is_new_customer", table_name="tariff_prices")
    op.drop_index("ix_tariff_prices_plan_id", table_name="tariff_prices")
    op.drop_table("tariff_prices")

    op.drop_index("ix_plans_target_audience", table_name="plans")
    op.drop_column("plans", "target_audience")
    op.drop_column("plans", "description")
