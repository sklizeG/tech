# Калькулятор ипотеки + GitHub Actions CI/CD

Практическая работа №3: автоматическая поставка фич на продуктовый Linux-сервер.

## Что здесь лежит

| Файл | Зачем |
|------|--------|
| `mortgage.py` | Формула аннуитетного платежа |
| `app.py` | Flask-сайт на порту 8080 |
| `templates/index.html` | Форма калькулятора |
| `test_mortgage.py` | Осмысленные pytest-тесты |
| `Dockerfile` | Сборка Docker-образа приложения |
| `deploy.sh` | Скрипт выкладки на продукт |

## Локальный запуск

```bash
cd mortgage_ci
python -m venv .venv
# Windows:
.venv\Scripts\activate
# Linux/macOS:
# source .venv/bin/activate
pip install -r requirements-ci.txt
pytest -v
python app.py
```

Откройте http://127.0.0.1:8080

## Контрольный расчёт

| Параметр | Значение |
|----------|----------|
| Сумма | 100000 |
| Ставка | 12% |
| Срок | 1 месяц |
| Платёж / всего | 101000 |
| Переплата | 1000 |

## Два отдельных workflow

1. **Tests** (`.github/workflows/test.yml`) — flake8 + pytest на GitHub-hosted runner  
2. **Deploy** (`.github/workflows/deploy.yml`) — Docker build + запуск на self-hosted runner продукта  

Их можно запускать вручную по отдельности: вкладка **Actions** → выбрать workflow → **Run workflow**.

Подробный разбор «для новичка»: [`docs/PRAKTIKA3_GITHUB_CICD.md`](../docs/PRAKTIKA3_GITHUB_CICD.md)
