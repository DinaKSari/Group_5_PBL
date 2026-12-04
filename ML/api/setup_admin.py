"""Interactively configure the local Flask admin account without echoing secrets."""
from __future__ import annotations

import secrets
from getpass import getpass
from pathlib import Path

from werkzeug.security import generate_password_hash

ENV_FILE = Path(__file__).resolve().parent / ".env"


def _read_values(lines: list[str]) -> dict[str, str]:
    values: dict[str, str] = {}
    for line in lines:
        stripped = line.strip()
        if not stripped or stripped.startswith("#") or "=" not in stripped:
            continue
        key, value = stripped.split("=", 1)
        values[key.strip()] = value.strip().strip('"').strip("'")
    return values


def main() -> int:
    if not ENV_FILE.is_file():
        print("ML/api/.env belum ada. Salin .env.example menjadi .env terlebih dahulu.")
        return 1

    lines = ENV_FILE.read_text(encoding="utf-8").splitlines()
    values = _read_values(lines)
    username = input("Username admin (default: admin): ").strip() or "admin"
    if len(username) > 100 or any(char.isspace() for char in username):
        print("Username maksimal 100 karakter dan tidak boleh mengandung spasi.")
        return 1

    password = getpass("Kata sandi admin (minimal 12 karakter): ")
    confirmation = getpass("Ulangi kata sandi admin: ")
    if len(password) < 12:
        print("Kata sandi minimal 12 karakter.")
        return 1
    if password != confirmation:
        print("Kata sandi tidak sama.")
        return 1

    replacements = {
        "FLASK_SECRET_KEY": values.get("FLASK_SECRET_KEY") or secrets.token_hex(32),
        "ADMIN_USERNAME": username,
        "ADMIN_PASSWORD_HASH": generate_password_hash(password),
    }
    updated: set[str] = set()
    output: list[str] = []
    for line in lines:
        stripped = line.strip()
        if stripped and not stripped.startswith("#") and "=" in stripped:
            key = stripped.split("=", 1)[0].strip()
            if key in replacements:
                output.append(f"{key}={replacements[key]}")
                updated.add(key)
                continue
        output.append(line)
    for key, value in replacements.items():
        if key not in updated:
            output.append(f"{key}={value}")

    ENV_FILE.write_text("\n".join(output).rstrip() + "\n", encoding="utf-8")
    print("Konfigurasi admin tersimpan lokal di ML/api/.env. Nilai rahasia tidak ditampilkan.")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
