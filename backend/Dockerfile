FROM python:3.12-slim-bookworm

ENV PYTHONUNBUFFERED=1
ENV PYTHONDONTWRITEBYTECODE=1
ENV PIP_DEFAULT_TIMEOUT=600
ENV PIP_RETRIES=15

WORKDIR /app

COPY requirements.txt .
RUN pip install --no-cache-dir --retries="$PIP_RETRIES" -r requirements.txt

COPY ./app ./app
COPY alembic alembic
COPY alembic.ini .

CMD ["sh", "-c", "alembic upgrade head && uvicorn app.main:app --host 0.0.0.0 --port 8000 --reload"]
