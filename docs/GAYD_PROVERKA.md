# Гайд: как проверить CI/CD (успех + специально сломанный тест)

Репозиторий: https://github.com/sklizeG/tech  
Приложение на продукте: http://127.0.0.1:8080  
Actions: https://github.com/sklizeG/tech/actions

Перед проверкой убедитесь:
1. Runner Online: **Settings → Actions → Runners** → `pr3-product-wsl` = Idle/Online  
2. WSL не «заснул» (откройте Ubuntu или выполните `wsl -d Ubuntu sleep infinity`)  
3. Сайт открывается: http://127.0.0.1:8080

---

## Часть 1. Успешный деплой (всё зелёное)

### Шаг 1. Запомните текущую версию на продукте

В PowerShell или браузере:

```powershell
curl http://127.0.0.1:8080/health
```

Пример ответа: `{"status":"ok","version":"9d2ea08"}`  
Запишите этот `version` — это «старая» версия.

### Шаг 2. Сделайте маленькое безопасное изменение

```powershell
cd "D:\Технологии внедрения\praktika 3\tech-github"
```

Откройте `mortgage_ci/README.md` и добавьте в конец строку, например:

```text
Проверка успешного деплоя: 2026-12-17
```

### Шаг 3. Отправьте на GitHub

```powershell
git add mortgage_ci/README.md
git commit -m "chore: demo successful deploy"
git push origin main
```

### Шаг 4. Смотрите Actions

1. Откройте https://github.com/sklizeG/tech/actions  
2. Сначала должен запуститься workflow **Tests**  
   - job **Linter (flake8)** — зелёный  
   - job **Pytest** — в логе `9 passed`  
3. Потом сам стартует workflow **Deploy**  
   - job **Docker build + product deploy** — зелёный  
   - в логе строка `Deployed .......`

### Шаг 5. Проверьте продукт

```powershell
curl http://127.0.0.1:8080/health
```

`version` должен **измениться** (новый короткий SHA коммита).

В браузере http://127.0.0.1:8080 :
- введите 100000 / 12 / 1  
- платёж **101000**, переплата **1000**  
- внизу «Версия …» = тот же SHA

**Это демонстрация успешного CI/CD.**

---

## Часть 2. Специально допускаем ошибку (деплой НЕ должен пройти)

Идея: ломаем тест → push → Tests красный → Deploy **не** выкатывает код → на сайте остаётся **старая** версия.

### Шаг 1. Снова запишите текущую версию

```powershell
curl http://127.0.0.1:8080/health
```

Например было `abc1234` — запомните.

### Шаг 2. Сломайте тест специально

Файл: `mortgage_ci/test_mortgage.py`  
Найдите функцию `test_one_month_with_interest` и **временно** замените:

```python
assert payment == 101_000
```

на

```python
assert payment == 100_000
```

(ожидаем неправильный ответ — тест обязан упасть)

### Шаг 3. Push

```powershell
git add mortgage_ci/test_mortgage.py
git commit -m "test: break expected payment to block deploy"
git push origin main
```

### Шаг 4. Что должно быть в Actions

1. **Tests** → job **Pytest** = **failed**  
   В логе будет примерно:
   ```text
   assert 101000.0 == 100000
   FAILED test_mortgage.py::test_one_month_with_interest
   ```
2. **Deploy**:
   - либо **не запустится**  
   - либо запустится, но job будет **skipped** из‑за условия `conclusion == 'success'`  

Главное: **плохой код на продукт не уедет**.

### Шаг 5. Проверьте, что версия на продукте НЕ изменилась

```powershell
curl http://127.0.0.1:8080/health
```

`version` должен остаться **тем же**, что был до сломанного push.

### Шаг 6. Обязательно почините тест

Верните:

```python
assert payment == 101_000
```

```powershell
git add mortgage_ci/test_mortgage.py
git commit -m "fix: restore control assertion"
git push origin main
```

Дождитесь зелёных **Tests** + **Deploy** — версия снова обновится.

**Это демонстрация, что ошибки не допускаются в продуктив.**

---

## Часть 3. Запуск тестов и деплоя ПО ОТДЕЛЬНОСТИ

| Что показать | Как |
|--------------|-----|
| Только тесты | Actions → **Tests** → **Run workflow** |
| Только деплой | Actions → **Deploy** → **Run workflow** |

Так видно, что это **два разных** workflow-файла, а не один большой скрипт.

---

## Часть 4. Построчный разбор `test_mortgage.py`

```python
"""Осмысленные тесты калькулятора ипотеки и веб-формы."""
```
Комментарий-описание модуля (документация).

```python
import pytest
from app import app
from mortgage import mortgage
```
Подключаем pytest, Flask-приложение и функцию расчёта.

```python
@pytest.fixture
def client():
    app.config["TESTING"] = True
    with app.test_client() as test_client:
        yield test_client
```
**Фикстура** `client` — «фейковый браузер» для тестов сайта.  
`TESTING = True` — тестовый режим Flask.  
`yield` отдаёт клиент в тесты, которые пишут `def test_...(client)`.

```python
def test_zero_rate():
    payment, total, overpay = mortgage(120_000, 0, 12)
    assert round(payment, 2) == 10_000
    assert total == 120_000
    assert overpay == 0
```
При ставке 0% просто делим сумму на месяцы: 120000/12 = 10000, переплаты нет.

```python
def test_one_month_with_interest():
    """Контрольный расчёт задания: 100000 / 12% / 1 мес."""
    payment, total, overpay = mortgage(100_000, 12, 1)
    assert payment == 101_000
    assert total == 101_000
    assert overpay == 1_000
```
**Главный тест из задания.** Именно его ломают в сценарии «ошибка блокирует деплой».

```python
def test_annuity_twelve_months():
    ...
```
Проверка аннуитета на 12 месяцев (числа с округлением).

```python
def test_invalid_negative_principal():
    with pytest.raises(ValueError, match="invalid input"):
        mortgage(-1, 12, 1)
```
Ожидаем **ошибку**, если сумма отрицательная.  
`pytest.raises` = «тест успешен, только если функция выбросила ValueError».

Аналогично:
- `test_invalid_zero_months` — срок 0 недопустим  
- `test_invalid_negative_rate` — отрицательная ставка недопустима  

```python
def test_health_endpoint(client):
    response = client.get("/health")
    assert response.status_code == 200
    payload = response.get_json()
    assert payload["status"] == "ok"
    assert "version" in payload
```
Проверяем endpoint здоровья (его смотрит деплой после выкладки).

```python
def test_calculator_form_get(client):
    response = client.get("/")
    assert response.status_code == 200
    assert "Калькулятор ипотеки".encode("utf-8") in response.data
```
Главная страница открывается и содержит заголовок.

```python
def test_calculator_form_post(client):
    response = client.post("/", data={...})
    ...
    assert "101000.00" in body
    assert "1000.00" in body
```
Отправляем форму как пользователь и проверяем, что в HTML есть правильные суммы.

---

## Часть 5. Построчный разбор CI/CD

### 5.1. `.github/workflows/test.yml` — только проверки

```yaml
name: Tests
```
Имя workflow во вкладке Actions.

```yaml
on:
  push:
    branches: [main]
    paths:
      - "mortgage_ci/**"
      - ".github/workflows/test.yml"
```
Запуск при push в `main`, **если** меняли папку калькулятора (или сам этот файл).

```yaml
  pull_request:
    paths:
      - "mortgage_ci/**"
```
То же для Pull Request.

```yaml
  workflow_dispatch:
```
Кнопка **Run workflow** — ручной запуск только тестов.

```yaml
jobs:
  lint:
    name: Linter (flake8)
    runs-on: ubuntu-latest
```
Job 1: линтер. Бежит на **облачной** машине GitHub (не на вашем сервере).

```yaml
    defaults:
      run:
        working-directory: mortgage_ci
```
Все `run:` внутри job выполняются в папке `mortgage_ci`.

```yaml
    steps:
      - uses: actions/checkout@v4
```
Скачать код репозитория.

```yaml
      - uses: actions/setup-python@v5
        with:
          python-version: "3.12"
```
Поставить Python 3.12.

```yaml
      - run: pip install flake8==7.1.2
      - run: flake8 .
```
Установить и запустить проверку стиля кода.

```yaml
  test:
    name: Pytest
    runs-on: ubuntu-latest
```
Job 2: тесты (отдельный job от линтера).

```yaml
      - run: pip install -r requirements-ci.txt
      - run: pytest -v
```
Поставить Flask/pytest и запустить все тесты из `test_mortgage.py`.

---

### 5.2. `.github/workflows/deploy.yml` — только выкладка

```yaml
name: Deploy
```
Второй workflow — отдельно от Tests.

```yaml
on:
  workflow_dispatch:
```
Можно запустить деплой вручную (без ожидания push).

```yaml
  workflow_run:
    workflows: ["Tests"]
    types: [completed]
    branches: [main]
```
Автоматически: «когда workflow Tests на main **закончился**».

```yaml
jobs:
  deploy:
    if: >
      github.event_name == 'workflow_dispatch' ||
      (github.event.workflow_run.conclusion == 'success' &&
       github.event.workflow_run.event == 'push')
```
**Самое важное условие защиты продукта:**

- если нажали кнопку — деплоим;  
- **или** если Tests завершились **успехом** после **push**;  
- если Tests **упали** — это условие ложно → деплой не выполняется.

```yaml
    runs-on: self-hosted
```
Job бежит на **вашем** продуктовом Linux (runner `pr3-product-wsl`), а не в облаке.

```yaml
    defaults:
      run:
        working-directory: mortgage_ci
        shell: bash
```
Команды в папке приложения, оболочка bash.

```yaml
      - uses: actions/checkout@v4
        with:
          ref: ${{ github.event.workflow_run.head_sha || github.sha }}
```
Скачать нужный коммит:  
после Tests берём SHA того прогона; при ручном запуске — текущий `github.sha`.

```yaml
      - run: bash deploy.sh
```
Запуск скрипта выкладки: Docker (если есть) или systemd/venv + проверка `/health`.

---

## Шпаргалка «что показывать на защите»

| Сценарий | Что видно |
|----------|-----------|
| A. Калькулятор | http://127.0.0.1:8080 → 101000 / 1000 |
| B. Зелёные тесты | Actions → Tests → `9 passed` |
| C. Успешный деплой | push → Tests green → Deploy green → новая version |
| D. Ошибка блокирует | сломанный assert → Tests red → version на продукте **не** меняется |
| E. По отдельности | Run workflow у Tests и у Deploy отдельно |

---

## Если Deploy висит в очереди

1. Settings → Actions → Runners → runner должен быть **Online**  
2. В WSL:  
   `sudo systemctl start actions.runner.sklizeG-tech.pr3-product-wsl.service`  
3. Не давайте WSL уснуть (`wsl -d Ubuntu sleep infinity`)
