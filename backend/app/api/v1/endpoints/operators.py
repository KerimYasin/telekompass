from fastapi import APIRouter, Depends
from sqlalchemy.ext.asyncio import AsyncSession
from sqlalchemy.future import select

from app.core.dependencies import get_db
from app.db.models.operator import Operator
from app.schemas.operator import OperatorResponse

router = APIRouter(prefix="/operators", tags=["operators"])


@router.get("", response_model=list[OperatorResponse])
async def list_operators(session: AsyncSession = Depends(get_db)):
    """List all active operators."""
    stmt = select(Operator).where(Operator.is_active == True)
    result = await session.execute(stmt)
    operators = result.scalars().all()
    return operators
