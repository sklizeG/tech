"""Flask-приложение: калькулятор ипотеки."""

from __future__ import annotations

import os
from pathlib import Path

from flask import Flask, render_template, request

from mortgage import mortgage

app = Flask(__name__)


def _read_version() -> str:
    env_ver = os.environ.get("APP_VERSION") or os.environ.get("GIT_SHA")
    if env_ver:
        return env_ver.strip()

    version_file = os.environ.get("APP_VERSION_FILE")
    candidates = []
    if version_file:
        candidates.append(Path(version_file))
    candidates.append(Path(__file__).resolve().parent / "VERSION")

    for path in candidates:
        try:
            if path.is_file():
                return path.read_text(encoding="utf-8").strip() or "dev"
        except OSError:
            continue
    return "dev"


@app.get("/health")
def health():
    version = _read_version()
    return {"status": "ok", "version": version}, 200


@app.route("/", methods=["GET", "POST"])
def index():
    result = None
    error = None
    form = {
        "principal": "100000",
        "rate": "12",
        "months": "1",
    }

    if request.method == "POST":
        form["principal"] = request.form.get("principal", "").strip()
        form["rate"] = request.form.get("rate", "").strip()
        form["months"] = request.form.get("months", "").strip()
        try:
            principal = float(form["principal"].replace(",", "."))
            rate = float(form["rate"].replace(",", "."))
            months = int(float(form["months"].replace(",", ".")))
            payment, total, overpay = mortgage(principal, rate, months)
            result = {
                "payment": round(payment, 2),
                "total": round(total, 2),
                "overpay": round(overpay, 2),
            }
        except (TypeError, ValueError) as exc:
            error = f"Ошибка ввода: {exc}"

    return render_template(
        "index.html",
        form=form,
        result=result,
        error=error,
        version=_read_version(),
    )


if __name__ == "__main__":
    app.run(host="0.0.0.0", port=8080, debug=True)
