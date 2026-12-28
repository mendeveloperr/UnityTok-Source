# UnityTok

UnityTok — независимая модификация TikTok для iOS. В проекте можно настроить оформление, просмотр видео, профиль, чаты и приватность. Проект не связан с TikTok или ByteDance.

## Версия

Стабильная версия — **1.2.0** для TikTok **48.2.0**. Изменения по версиям собраны в [CHANGELOG.md](CHANGELOG.md).

## Структура

- [src/Core](src/Core) — версия, общие настройки и диагностика.
- [src/UI](src/UI) — меню UnityTok и его компоненты.
- [src/Features](src/Features) — функции мода.
- [src/Hooks](src/Hooks) — интеграция с интерфейсом TikTok.
- [build](build) и [tools](tools) — сборка и проверка модуля.

## Сборка модуля

Для сборки нужны Theos, SDK iPhoneOS 16.5 и ключ подписи модуля. Из корня репозитория запустите в Bash

```bash
export THEOS="$HOME/theos"
export UNITYTOK_SIGN_KEY="$HOME/.config/unitytok/release-signing.pem"
bash build/build.sh
```

Результат — `src/.theos/obj/arm64/UnityTok.dylib`. Упаковка IPA и подпись приложения для установки выполняются отдельно. Не добавляйте закрытые ключи и IPA в репозиторий.

## О проекте

UnityTok — независимая переработка ранее существовавшего мода. Права на исходные компоненты сохраняются за их авторами. Ветка разработки может опережать стабильную сборку.

[Стабильные версии](https://github.com/mendeveloperr/UnityTok-Source/releases) · [Telegram](https://t.me/unitytok)
