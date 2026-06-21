# Password Manager — Дипломный проект БГТУ
## Стек
- Flutter 3.44, таргеты: Linux + Android
- Шифрование: AES-256-GCM (encrypt ^5.0.3)
- Хэш пароля: Argon2id (argon2 ^1.0.1)
- БД: SQLite (sqflite ^2.4.1)
- Состояние: flutter_bloc ^8.1.6
- DI: get_it ^7.7.0
- ID: uuid ^4.5.3
- Хранение хэша: shared_preferences ^2.5.3

## Формат шифрования
base64(iv):base64(ciphertext)

## Argon2id
Memory: 4096 KiB, Iterations: 3, Parallelism: 1, Salt: 16 байт, Hash: 32 байта
