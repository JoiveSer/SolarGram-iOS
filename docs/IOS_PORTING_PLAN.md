# SolarGram-iOS: Архитектура и 1:1 портирование (`release-13.2`)

Репозиторий построен на официальной ветке `TelegramMessenger/Telegram-iOS` (`release-13.2`, Swift 6 / Bazel `9.2.0` / Xcode `27.1`) как полноценный нативный iOS-клиент с функциональным паритетом к `SolarGram Desktop v1.0.2`.

## Инфраструктура, CI и Sideload

1. **GitHub Actions ([.github/workflows/solargram-ios.yml](../.github/workflows/solargram-ios.yml), [.github/actions/prepare-apple-toolchain/action.yml](../.github/actions/prepare-apple-toolchain/action.yml))**:
   - Сборка на раннере `xcode-27` (`arm64`, Xcode `27.1`) с очисткой неиспользуемых кэшей/версий Xcode и установкой `MetalToolchain` / `ccache`.
   - Сборка в `release_arm64` с `--disableExtensions` и `--skipDsym` (`build-system/Make/Make.py`) и фиктивными сертификатами `build-system/fake-codesigning` для последующей переподписи через Sideloadly / AltStore / SideStore / E-Sign.
2. **Sideload без платного App Group (`submodules/TelegramUI/Sources/AppDelegate.swift`)**:
   - Если `FileManager.default.containerURL(forSecurityApplicationGroupIdentifier:)` возвращает `nil` при переподписи бесплатным Apple ID, используется локальный каталог `Application Support/SolarGramGroup` (предотвращает ошибку запуска **Error 2**).
3. **Изоляция Postbox (`build-system/Make/PostboxImportCheck.py`)**:
   - Весь код работы с `Postbox`, `MessageAttribute`, `Transaction` и `MediaBox` изолирован внутри `submodules/TelegramCore/Sources/SolarGram/`. Модули `SettingsUI`, `PeerInfoScreen`, `ChatListUI`, `PasscodeUI` и `TelegramUI` взаимодействуют только с публичными типами и extension'ами `TelegramCore`.

## Реализованные нативные модули

### 1. Ядро (`submodules/TelegramCore/Sources/SolarGram/`)
- `SolarSettings.swift` — `SolarSettings` + `SolarSettingsStore.shared` (`UserDefaults` + `ValuePromise`), включая трёхпозиционный `SolarDeletedSaveMode`:
  - `.off` — стандартное поведение Telegram;
  - `.untilRestart` — режим «Только до перезахода» (сообщение остаётся в чате с меткой `🧹` до закрытия/перезапуска приложения, после чего удаляется из `Postbox` и памяти);
  - `.persistent` — режим «Навсегда (перезаход)» (по умолчанию; сохраняет сообщение и вложения в `Postbox` + локальное хранилище `Application Support/SolarMessageVault/persistent_records.json` и `Attachments/`).
- `SolarDeletedMessageAttribute.swift` — кастомный `MessageAttribute` (`deletedAt`, `sessionId`, `isSessionOnly`), зарегистрированный в `AccountManager.swift` (`declareEncodable`), и `solarPurgeExpiredSessionMessages(postbox:)`, запускаемый в `Account.swift` при инициализации аккаунта.
- `SolarMessageVault.swift` — перехват удалений и редактирований (`retainDeletedMessage`, `archiveEdit`, `archiveHistoryRange`), резервное копирование медиа до 64 МБ на файл и API выборки для UI-архива.
- `SolarOutgoingGuard.swift` — защита исходящих: очистка UTM/трекеров в URL, Anti-Caps, автозамены (`->`, `--`), Pangu CJK/Latin пробелы, удаление шаблонов дисклеймеров и перехват/блокировка случайной пересылки свежего 5-значного кода входа от сервисного аккаунта `777000`.
- `SolarGuards.swift` — `SolarStreakStore` (ежедневные серии общения 🔥), `SolarActivityRadarStore` (журнал смен онлайн/оффлайн и событий защиты), `SolarRegexMatcher` (компиляция и кэширование до 32 regex с лимитом времени и `stripZalgo`), `SolarDuressSecurity` (SHA-256 хеш и проверка экстренного Duress PIN).
- `SolarGramEngine.swift` — `TelegramEngine.Messages.solarApplyStoryAutoHideToAll()`, `TelegramEngine.Peers.solarBanUserInAllOwnedChannels(userId:)`, `TelegramEngine.Peers.solarFormatPeerIdText(peerId:)`.

### 2. Хуки в `TelegramCore`
- **Ghost Mode**: `SynchronizePeerReadState.swift` (`channels.readHistory` / `messages.readHistory`), `ManagedSynchronizeViewStoriesOperations.swift` (`stories.readStories`), `ManagedAccountPresence.swift` (`account.updateStatus` + `eternalOnline`), `ManagedLocalInputActivities.swift` (`messages.setTyping`).
- **Anti-Recall & History**: `StateReplay+Messages.swift` (`applyAddMessages` — наблюдение `777000` и Streaks; `applyDeleteMessagesWithGlobalIds`, `applyDeleteMessages`, `applyUpdateMinAvailableMessage` — сохранение удалённых; `applyEditMessage` — сохранение предыдущей версии текста).
- **OutgoingGuard**: `EnqueueMessage.swift` (блокировка утечки 5-значного кода `777000`, применение `processOutgoingText`, тихая отправка в Ghost Mode, пересылка без автора).
- **Exclusives & Helpers**: `StateReplay+Peers.swift` (радар онлайн/оффлайн), `Stories.swift` (`autoHideStoryUserIds` в `apiInputPrivacyRules`), `MessageUtils.swift` и `PeerUtils.swift` (`forcedCopy` для несекретных чатов).

### 3. UI и клиентские хуки
- **Многоэкранные настройки (`submodules/SettingsUI/Sources/SolarGram/`)**:
  - `SolarGramSettingsController.swift` — хаб `SolarGram Settings` и 6 подэкранов: Ghost Mode, Анти-удаление и история (выбор 3 режимов, префикс/метка, параметры медиа), OutgoingGuard, Эксклюзивы SolarGram, Фильтры и контент, Интерфейс и подтверждения.
  - `SolarArchiveAndRadarControllers.swift` — нативные экраны «Архив сообщений», «Радар активности», менеджеры списков числовых ID (с батч-скрытием сторис и Auto-Ban во всех каналах) и редактор Regex-правил.
  - Точка входа в настройках: `PeerInfoSettingsItems.swift` / `PeerInfoScreenSettingsActions.swift` (`submodules/TelegramUI/Components/PeerInfo/PeerInfoScreen/`).
- **Контекстное меню и профили**:
  - `ChatInterfaceStateContextMenus.swift` — пункт «История правок (N)» и копирование текста удалённых сообщений.
  - `PeerInfoProfileItems.swift` — отображение `Peer ID` (`Bot API` / `Raw ID`) для пользователей, каналов и групп, строка огонька `Огонёк (Streak)` и меню «SolarGram: Защита и Сторис» на профиле контакта.
- **Лента, чаты, сторис, пароль и форматирование**:
  - `ChatHistoryEntriesForView.swift` (скрытие просроченных временных удалённых сообщений, Regex-фильтр, Zalgo-очистка, фильтрация рекламы);
  - `StringForMessageTimestampStatus.swift` (секунды времени и префикс `🧹` на удалённых сообщениях);
  - `ChatHistoryListNode.swift` (принудительное копирование);
  - `AccountContext.swift` (локальный Premium-флаг UI без серверных лимитов);
  - `ChatListController.swift`, `ChatListNodeEntries.swift`, `ChatListItem.swift` (скрытие сторис/чатов, отображение огоньков `🔥N`);
  - `PasscodeEntryController.swift` (проверка Duress PIN → активация `decoyModeActive`, сброс при вводе реального PIN);
  - `NumericFormat.swift` (отключение округления счётчиков).
