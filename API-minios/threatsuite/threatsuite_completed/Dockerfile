""" 
Copyright © 2024 Devin B. Royal.
All Rights reserved.
"""
FROM python:3.11-slim

WORKDIR /app

# system deps for many python packages
RUN apt-get update && apt-get install -y --no-install-recommends \
    build-essential \
    ca-certificates \
    && rm -rf /var/lib/apt/lists/*

COPY requirements.txt /app/requirements.txt
RUN pip install --no-cache-dir -r /app/requirements.txt

# copy project
COPY . /app

# expose default port for uvicorn
EXPOSE 8000

ENV PYTHONUNBUFFERED=1
CMD ["gunicorn", "app.main:app", "-k", "uvicorn.workers.UvicornWorker", "-b", "0.0.0.0:8000", "--timeout", "120"]
