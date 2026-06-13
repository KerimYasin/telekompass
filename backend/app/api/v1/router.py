from fastapi import APIRouter

from app.api.v1.endpoints import auth, plans, operators, news, health, recommendations, admin

api_router = APIRouter()

api_router.include_router(health.router)
api_router.include_router(auth.router)
api_router.include_router(plans.router)
api_router.include_router(operators.router)
api_router.include_router(news.router)
api_router.include_router(recommendations.router)
api_router.include_router(admin.router)
