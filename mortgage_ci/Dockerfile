# Образ приложения «Калькулятор ипотеки»
FROM python:3.12-slim

WORKDIR /app

# Сначала зависимости — так Docker лучше кэширует слои
COPY requirements.txt .
RUN pip install --no-cache-dir -r requirements.txt

# Потом код приложения
COPY app.py mortgage.py ./
COPY templates/ ./templates/

# Версия по умолчанию (при деплое перезапишем через -e APP_VERSION=...)
ENV APP_VERSION=dev
EXPOSE 8080

# gunicorn слушает порт 8080 внутри контейнера
CMD ["gunicorn", "-b", "0.0.0.0:8080", "app:app"]
