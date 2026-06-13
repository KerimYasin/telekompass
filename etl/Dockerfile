FROM python:3.12-slim

ENV PYTHONUNBUFFERED=1
ENV PYTHONDONTWRITEBYTECODE=1
# Yavaş ağlar: varsayılan pip timeout (~15s) ile büyük wheel indirmeleri kesilir
ENV PIP_DEFAULT_TIMEOUT=600
ENV PIP_RETRIES=15

WORKDIR /etl

RUN apt-get update --yes \
    && apt-get install --yes --no-install-recommends build-essential gcc \
    && rm -rf /var/lib/apt/lists/*

COPY requirements.txt .
RUN pip install --no-cache-dir --retries="$PIP_RETRIES" -r requirements.txt

COPY . .

CMD ["python", "main.py"]
