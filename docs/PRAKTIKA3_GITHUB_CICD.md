# Практическая №3: CI/CD на GitHub — разбор «на пальцах»

Этот документ объясняет работу так, чтобы было понятно с нуля.

---

## 1. О чём задание одной фразой

Вы пишете код **дома на компьютере**.  
Когда готово — делаете `git push` в **GitHub**.  
GitHub **сам** запускает тесты.  
Если тесты зелёные — код **сам** попадает на **продуктовый сервер** (Linux-ВМ), и сайт обновляется.

Раньше в задании писали GitLab — мы делаем то же самое на **GitHub Actions**.

---

## 2. Три «комнаты» (контура)

Представьте три комнаты в квартире:

```
┌─────────────────┐     push      ┌─────────────────┐     deploy     ┌─────────────────┐
│ 1. Ноутбук      │ ───────────► │ 2. GitHub       │ ─────────────► │ 3. Продукт      │
│ (пишете код)    │              │ (тесты + CI/CD) │                │ (сайт для юзеров)│
└─────────────────┘              └─────────────────┘                └─────────────────┘
```

| Комтур | Где у нас | Что делает |
|--------|-----------|------------|
| Разработка | Ваш Windows-ПК | Правите код, ничего не ломает у «пользователей» |
| GitHub | https://github.com/sklizeG/tech | Хранит код, гоняет pipeline |
| Продукт | Linux (WSL Ubuntu / ВМ) | Крутит калькулятор на порту 8080 |

**Важно:** пока вы только редактируете файлы локально — на продукте ничего не меняется. Меняется только после успешного CI/CD.

---

## 3. Что такое CI и что такое CD

- **CI (Continuous Integration)** — «постоянная проверка»: после push автоматически гоняются тесты (и линтер).
- **CD (Continuous Delivery/Deployment)** — «постоянная доставка»: после успешной проверки код сам выкатывается на продукт.

В этой работе они **разведены по двум разным файлам** (workflow), чтобы можно было запускать тесты и деплой **по отдельности**.

| Файл | Имя в GitHub Actions | Что делает |
|------|----------------------|------------|
| `.github/workflows/test.yml` | **Tests** | flake8 + pytest |
| `.github/workflows/deploy.yml` | **Deploy** | Docker-образ + запуск на продукте |

---

## 4. Карта папок проекта

```
tech/                          ← репозиторий GitHub
├── .github/workflows/
│   ├── test.yml               ← только тесты (отдельно!)
│   └── deploy.yml             ← только деплой (отдельно!)
├── mortgage_ci/               ← само приложение
│   ├── mortgage.py            ← математика кредита
│   ├── app.py                 ← веб-сайт (Flask)
│   ├── templates/index.html   ← форма в браузере
│   ├── test_mortgage.py       ← тесты
│   ├── Dockerfile             ← как упаковать в Docker
│   ├── deploy.sh              ← скрипт выкладки
│   ├── requirements.txt       ← зависимости для прода
│   └── requirements-ci.txt    ← зависимости для тестов (+ flake8)
├── prod/
│   └── setup-github-runner.sh ← установка runner на Linux
└── docs/
    └── PRAKTIKA3_GITHUB_CICD.md  ← этот файл
```

---

## 5. Как работает приложение (очень коротко)

1. Функция `mortgage()` считает платёж, итоговую сумму и переплату.
2. Flask (`app.py`) показывает форму и принимает числа с сайта.
3. Адрес здоровья: `GET /health` → `{"status":"ok","version":"..."}`.
4. Контрольный пример из задания: **100000 ₽, 12%, 1 месяц → платёж 101000, переплата 1000**.

---

## 6. Разбор workflow Tests (построчно, простыми словами)

Файл: `.github/workflows/test.yml`

### Заголовок и когда запускать

```yaml
name: Tests
```
Имя, которое видно во вкладке **Actions**.

```yaml
on:
  push:
    branches: [main]
    paths:
      - "mortgage_ci/**"
  pull_request:
    paths:
      - "mortgage_ci/**"
  workflow_dispatch:
```

Это значит:

- при **push в main** (если трогали `mortgage_ci`) — запуск;
- при **Pull Request** — запуск;
- **workflow_dispatch** — кнопка «Run workflow» вручную (тесты без деплоя).

### Job «lint»

```yaml
jobs:
  lint:
    runs-on: ubuntu-latest
```

GitHub даёт временный чистый Linux и на нём:

1. `actions/checkout` — скачивает ваш код;
2. ставит Python 3.12;
3. ставит `flake8`;
4. запускает `flake8 .` — проверяет стиль (осложнённая часть задания).

Если линтер нашёл грубые ошибки стиля — job красный.

### Job «test»

Отдельный job (тоже на `ubuntu-latest`):

1. скачивает код;
2. `pip install -r requirements-ci.txt`;
3. `pytest -v` — гоняет `test_mortgage.py`.

Почему тесты «осмысленные»:

- проверяют контрольный расчёт 101000;
- проверяют нулевую ставку;
- проверяют ошибки на плохих входных данных;
- проверяют `/health` и HTML-форму.

**Тесты живут в отдельном Python-файле** `test_mortgage.py` — как требует задание.

---

## 7. Разбор workflow Deploy

Файл: `.github/workflows/deploy.yml`

### Когда запускается

```yaml
on:
  workflow_dispatch:
  workflow_run:
    workflows: ["Tests"]
    types: [completed]
    branches: [main]
```

- **вручную** — только деплой (удобно на защите);
- **автоматически** — когда workflow **Tests** на `main` **завершился**.

Дальше в job стоит фильтр:

```yaml
if: >
  github.event_name == 'workflow_dispatch' ||
  (github.event.workflow_run.conclusion == 'success' &&
   github.event.workflow_run.event == 'push')
```

Перевод: деплоим, если нажали кнопку **или** если Tests прошли успешно после push.  
Если тесты красные — деплой **не поедет** на продукт.

### Где выполняется

```yaml
runs-on: [self-hosted, pr3-product]
```

Это **не** облачный компьютер GitHub, а **ваш продуктовый Linux**, куда вы установили GitHub Actions Runner с меткой `pr3-product`.

### Что делает шаг деплоя

```yaml
- run: bash deploy.sh
```

Скрипт `deploy.sh`:

1. `docker build` — собирает образ приложения (осложнённая часть);
2. останавливает старый контейнер;
3. запускает новый на порту **8080**;
4. пишет короткий SHA коммита в `APP_VERSION`;
5. проверяет `http://127.0.0.1:8080/health`, пока в ответе не появится этот SHA.

Итог: после успешного push сайт на продукте показывает новую «Версию ……» внизу страницы.

---

## 8. Зачем Docker

Без Docker на сервере нужно вручную ставить Python, venv, зависимости…  
С Docker вы говорите: «вот рецепт образа» (`Dockerfile`), и на продукте всегда один и тот же способ запуска:

```text
код + зависимости → образ → контейнер на :8080
```

Это как коробка с приложением: собрали один раз — запускаете везде одинаково.

---

## 9. Как настроить продуктовый runner (один раз)

На Linux-ВМ (или WSL Ubuntu с systemd):

1. Установите Docker (`docker` должен работать без ошибок).
2. На GitHub: **Settings → Actions → Runners → New self-hosted runner**.
3. Скопируйте token.
4. Выполните:

```bash
export RUNNER_TOKEN=ВАШ_ТОКЕН
bash prod/setup-github-runner.sh
```

5. В списке Runners статус должен стать **Idle / Online**, labels: `self-hosted`, `pr3-product`.

Без этого workflow **Deploy** будет висеть в очереди (некому выполнять job).

---

## 10. Сценарии для защиты / отчёта

### A. Работает калькулятор

1. Откройте http://IP_ПРОДУКТА:8080  
2. Введите 100000 / 12 / 1  
3. Увидите 101000 и переплату 1000  
4. Внизу — «Версия \<короткий_sha\>»

### B. Зелёные тесты отдельно

1. GitHub → **Actions** → **Tests** → **Run workflow**  
2. Откройте job **Pytest**  
3. В логе: `9 passed`  
4. Job **Deploy при этом можно не запускать** — вот оно, «по отдельности»

### C. Деплой отдельно

1. Actions → **Deploy** → **Run workflow**  
2. На продукте обновится контейнер и версия в `/health`

### D. Автоматика после push

1. Поменяйте код локально  
2. `git add` → `git commit` → `git push`  
3. Сначала зеленеет **Tests**  
4. Потом сам стартует **Deploy**  
5. На продукте новая версия

### E. Падение теста блокирует выкладку

1. Временно сломайте assert (например `assert payment == 100_000`)  
2. Push  
3. **Tests** = failed  
4. **Deploy** не выкатывает плохой код (условие `conclusion == success`)  
5. На сайте остаётся **старая** версия  
6. Верните assert и снова push

---

## 11. Шпаргалка команд

```bash
# локально
cd mortgage_ci
pip install -r requirements-ci.txt
flake8 .
pytest -v

# отправить на GitHub
git add .
git commit -m "feat: ..."
git push origin main

# на продукте проверить
curl http://127.0.0.1:8080/health
docker ps
```

---

## 12. GitLab → GitHub: что заменили

| Было (GitLab) | Стало (GitHub) |
|---------------|----------------|
| `.gitlab-ci.yml` | два файла в `.github/workflows/` |
| GitLab Runner | GitHub Actions self-hosted runner |
| `CI_COMMIT_SHORT_SHA` | `GITHUB_SHA` (первые 7 символов) |
| `CI_PIPELINE_ID` | `GITHUB_RUN_ID` / тег образа |
| Stages test/deploy в одном файле | **Отдельные workflows** Tests и Deploy |
| UI GitLab → CI/CD | UI GitHub → **Actions** |

Идея задания не изменилась: **push → проверка → автоматическая поставка на продукт**.
