# Установка SolarGram iOS (Sideload)

GitHub Actions собирает `.ipa` с тестовой подписью (`fake-codesigning`) и отключёнными системными расширениями (`--disableExtensions`), чтобы сборка без проблем переподписывалась под бесплатный или платный Apple ID.

В `AppDelegate.swift` встроен безопасный **App Group Fallback** (`Application Support/SolarGramGroup`), поэтому приложение не падает на экране **Error 2** даже при установке через бесплатный Apple ID, AltStore, SideStore или E-Sign (где Apple не выдаёт App Groups).

## Перед первой сборкой в GitHub Actions

В настройках репозитория (**Settings → Secrets and variables → Actions**) добавьте два секрета от `https://my.telegram.org/apps`:

- `TELEGRAM_API_ID`
- `TELEGRAM_API_HASH`

## Варианты установки `.ipa` на iPhone

### 1. Sideloadly (Windows / macOS) — проще всего для теста с ПК
1. Подключите iPhone по кабелю.
2. Перетащите `SolarGram-iOS-*.ipa` в **Sideloadly**.
3. В разделе **Advanced Options → Anisette / Signing** включите **Change Bundle ID** (например `com.joive.solargram`), чтобы SolarGram стоял рядом с обычным Telegram.
4. Укажите свой Apple ID, нажмите **Start**.
5. На iPhone: **Настройки → Основные → VPN и управление устройством** → доверять профилю разработчика.

### 2. SideStore / AltStore (обновление прямо с iPhone без ПК каждые 7 дней)
1. Импортируйте `SolarGram-iOS-*.ipa` в SideStore / AltStore на iPhone.
2. Если установщик предлагает сохранить/удалить Extensions — выбирайте без Extensions (они уже отключены в sideload-сборке).
3. Подпись обновляется по Wi-Fi / WireGuard на самом iPhone раз в 7 дней.

### 3. TrollStore (iOS 14.0 – 17.0, без лимита 7 дней)
- Поделитесь `.ipa` прямо в TrollStore — переподпись Apple ID не требуется.
