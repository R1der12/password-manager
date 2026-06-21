# Менеджер паролей

Дипломный проект — кроссплатформенный менеджер паролей с локальным хранилищем и облачной синхронизацией. Разработан на Flutter, поддерживает Linux и Android.

## Возможности

- Хранение паролей с шифрованием AES-256-GCM
- Мастер-пароль защищён хэшем Argon2id
- Генератор надёжных паролей
- Поиск по записям
- Копирование логина и пароля в буфер одной кнопкой
- Облачная синхронизация между устройствами (опционально)
- Светлая и тёмная тема
- Сброс приложения при утере мастер-пароля

## Стек технологий

| Слой | Технология |
|------|-----------|
| UI | Flutter 3.44, Material 3 |
| Шифрование | AES-256-GCM (`encrypt`), Argon2id (`argon2`) |
| База данных | SQLite (`sqflite`) |
| Состояние | flutter_bloc |
| Бэкенд | FastAPI + PostgreSQL |
| Контейнеризация | Docker + Docker Compose |

---

## Установка на Arch Linux

### 1. Зависимости

```bash
sudo pacman -S flutter dart docker docker-compose sqlite
sudo systemctl enable --now docker
sudo usermod -aG docker $USER
```

> После добавления в группу docker — перелогиниться.

### 2. Клонирование репозитория

```bash
git clone https://github.com/R1der12/password-manager.git
cd password-manager
```

### 3. Установка пакетов Flutter

```bash
flutter pub get
```

### 4. Запуск приложения на Linux

```bash
flutter run -d linux
```

### 5. Сборка релизного бинарника

```bash
flutter build linux --release
```

Готовый файл: `build/linux/x64/release/bundle/password_manager`

---

## Установка на Android

### Сборка APK

На Linux-машине с установленным Flutter и Android SDK:

```bash
flutter build apk --release
```

Готовый файл: `build/app/outputs/flutter-apk/app-release.apk`

### Установка на смартфон

1. **Включить установку из неизвестных источников:**
   Настройки → Безопасность → Установка неизвестных приложений → разрешить для файлового менеджера

2. **Передать APK на телефон** (любым способом):
   - USB-кабель (режим передачи файлов MTP)
   - Telegram / Google Drive
   - ADB: `adb install build/app/outputs/flutter-apk/app-release.apk`

3. Открыть APK через файловый менеджер и установить

> Минимальная версия Android: 5.0 (API 21)

---

## Облачная синхронизация (опционально)

Синхронизация работает через собственный сервер. Данные на сервере хранятся **только в зашифрованном виде** — сервер никогда не видит пароли в открытом тексте.

### Запуск сервера

```bash
docker compose up -d
```

API поднимается на порту `8000`. PostgreSQL запускается автоматически.

### Подключение в приложении

1. Нажать иконку облака в верхнем правом углу
2. Ввести URL сервера: `http://<IP-адрес>:8000`
3. Ввести email и придумать пароль для аккаунта
4. Поставить галочку **"Создать новый аккаунт"** → **Зарегистрироваться**

> Мастер-пароль должен совпадать на всех устройствах — он является ключом шифрования.

### Управление сервером

Просмотр пользователей:
```bash
docker exec password-manager-db-1 psql -U postgres -d password_manager -c "SELECT id, email FROM users;"
```

Очистить базу полностью:
```bash
docker exec password-manager-db-1 psql -U postgres -d password_manager -c "TRUNCATE users CASCADE;"
```

Остановить сервер:
```bash
docker compose down
```

---

## Структура проекта

```
lib/
├── app/            # Точка входа, темы, маршрутизация
├── auth/           # Мастер-пароль, BLoC авторизации
├── core/
│   ├── crypto/     # AES-256-GCM + Argon2id
│   ├── generator/  # Генератор паролей
│   ├── models/     # Модель PasswordEntry
│   ├── network/    # HTTP-клиент для синхронизации
│   └── storage/    # SQLite CRUD
├── passwords/      # Список, детали, BLoC паролей
└── sync/           # Диалог синхронизации

backend/
├── main.py         # FastAPI приложение
├── routes.py       # Эндпоинты: /auth, /vault
├── models.py       # SQLAlchemy модели
├── schemas.py      # Pydantic схемы
└── database.py     # Подключение к PostgreSQL
```

---

## Безопасность

- Мастер-пароль **никогда не хранится** — только его Argon2id-хэш
- Ключ шифрования выводится из мастер-пароля через Argon2id при каждом входе
- На сервер отправляются только зашифрованные блобы
- JWT-токен истекает через 7 дней
