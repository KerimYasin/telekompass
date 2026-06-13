"""Add billing_period column to plans table

Revision ID: 003_add_billing_period
Revises: 002_tariff_pricing
Create Date: 2026-05-04 15:45:00.000000

Değişiklikler:
  - plans tablosuna: billing_period (VARCHAR 10, default='monthly') eklendi
    Olası değerler: 'daily' | 'weekly' | 'monthly'
    Haftalık ve günlük paketler CSV'den otomatik tespit edilir.
"""

from alembic import op
import sqlalchemy as sa

revision = "003_add_billing_period"
down_revision = "002_tariff_pricing"
branch_labels = None
depends_on = None


def upgrade() -> None:
    op.add_column(
        "plans",
        sa.Column(
            "billing_period",
            sa.String(10),
            nullable=False,
            server_default="monthly",
        ),
    )
    op.create_index("ix_plans_billing_period", "plans", ["billing_period"])

    # Mevcut kayıtlarda tarife adından periyot güncelle (haftalık tespiti)
    op.execute("""
        UPDATE plans
        SET billing_period = 'weekly'
        WHERE LOWER(name) LIKE '%haftalık%'
           OR LOWER(name) LIKE '%haftalik%'
           OR LOWER(name) LIKE '%weekly%'
           OR LOWER(name) LIKE '%7 gün%'
    """)
    op.execute("""
        UPDATE plans
        SET billing_period = 'daily'
        WHERE LOWER(name) LIKE '%günlük%'
           OR LOWER(name) LIKE '%gunluk%'
           OR LOWER(name) LIKE '%daily%'
    """)


def downgrade() -> None:
    op.drop_index("ix_plans_billing_period", table_name="plans")
    op.drop_column("plans", "billing_period")
