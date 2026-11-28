# SolarGram-iOS: Архитектура и план портирования (`release-13.2`)

Репозиторий построен на официальной ветке `TelegramMessenger/Telegram-iOS` (`release-13.2`, Swift 6 / Bazel `9.2.0` / Xcode `27.1`) с модульной адаптацией проверенных решений из OSS-клиентов `mapix3/AyuGram-iOS`, `neosay-dev/VoidGram`, `decoder-dev/Telegram-iOS`, `Swiftgram/Telegram-iOS` и `RegramDev/Regram-ios`.

## Базовая инфраструктура и Sideload (выполнено)

1. **GitHub Actions (`.github/workflows/solargram-ios.yml`, `.github/actions/prepare-apple-toolchain/action.yml`)**:
   - Сборка на раннере `xcode-27` (arm64, Xcode `27.1`).
   - Очистка неиспользуемых версий Xcode, кэшей симуляторов, Android/dotnet для предотвращения нехватки диска во время сборки WebRTC/TDLib/FFmpeg.
   - Автопроверка и доустановка `MetalToolchain`, установка `ccache`, фильтрация предупреждений в логах (`build-system/Make/SolarCiHelper.py`), сохранение кэша Bazel с `if: ${{ !cancelled() }}`.
   - Сборка в `release_arm64` с `--disableExtensions` и `--skipDsym` (расширения `build-system/Make/Make.py`) и сертификатами `build-system/fake-codesigning`.
2. **Sideload без платного App Group (`submodules/TelegramUI/Sources/AppDelegate.swift`)**:
   - Встроен fallback: если `FileManager.default.containerURL(forSecurityApplicationGroupIdentifier:)` возвращает `nil` при переподписи бесплатным сертификатом (Sideloadly / SideStore / AltStore / E-Sign), база данных ищет fallback в `Application Support/SolarGramGroup`, предотвращая экран **Error 2**.
3. **Изоляция Postbox (`build-system/Make/PostboxImportCheck.py`)**:
   - Весь код, касающийся базы сообщений, локальной истории и перехвата апдейтов, размещается внутри `submodules/TelegramCore/Sources/SolarGram/`. Модули `SettingsUI` и `TelegramUI` работают с ним только через публичные типы `TelegramCore`.

## Текущий статус модулей (v1 baseline)

| Модуль | Статус | Реализация в коде |
|---|---|---|
| `SolarSettingsStore` | Готово | `submodules/TelegramCore/Sources/SolarGram/SolarSettings.swift` |
| Хаб настроек SolarGram | Готово | `submodules/SettingsUI/Sources/SolarGram/SolarGramSettingsController.swift` + пункт в `PeerInfoSettingsItems.swift` |
| Ghost Mode: не читать сообщения | Готово | `submodules/TelegramCore/Sources/State/SynchronizePeerReadState.swift` (`channels.readHistory` / `messages.readHistory`) |
| Ghost Mode: не смотреть истории | Готово | `submodules/TelegramCore/Sources/State/ManagedSynchronizeViewStoriesOperations.swift` (`stories.readStories`) |
| Ghost Mode: скрывать онлайн | Готово | `submodules/TelegramCore/Sources/State/ManagedAccountPresence.swift` (`account.updateStatus`) |
| Ghost Mode: скрывать набор текста | Готово | `submodules/TelegramCore/Sources/State/ManagedLocalInputActivities.swift` (`messages.setTyping`) |

## Поэтапный план переноса остальных функций

### Этап 2: Anti-Recall и История редактирования (доноры: `VoidGram`, `decoder-dev`, `AyuGram-iOS`)
1. **Перехват `updateDeleteMessages` / `updateDeleteChannelMessages`**:
   - В `submodules/TelegramCore/Sources/State/` (`StateReplay+Messages.swift` и `UpdatesApiUtils.swift`) при включённом `SolarSettings.saveDeletedMessages` сохранять копию удаляемых сообщений с кастомным `SolarDeletedMessageAttribute` вместо удаления из Postbox.
2. **Перехват `updateEditMessage`**:
   - Сохранять предыдущий текст в `SolarMessageHistoryStore` при `SolarSettings.saveEditHistory`.
3. **UI отображение**:
   - Префикс `🧹` в `ChatMessageDateAndStatusNode` / `StringForMessageTimestampStatus.swift` и экран **История правок / Удалённые сообщения**.
   - Проактивное доскачивание медиа и экспорт/импорт локального архива в `Application Support`.

### Этап 3: Сохранение защищённого контента и медиа (донор: `decoder-dev`, `Swiftgram`)
1. **No Copy & Download Restrictions**: разрешать копирование текста и сохранение медиа/сторис в фотоплёнку без ограничения `nodownload` и без серверного Premium-статуса (только локальное поведение сохранения).
2. **Локальный Regex-фильтр (`SolarRegexFilters`)**: фильтрация спама и сообщений в `ChatHistoryEntriesForView.swift` с кешируемыми `NSRegularExpression`.

### Этап 4: Уникальные функции SolarGram (порт с Desktop C++)
1. **Авто-скрытие сторис/канала для выбранных контактов (`autoHideStoryUserIds`)**:
   - Фильтр в момент публикации истории и авто-обновление через `TelegramCore/Sources/TelegramEngine/Messages/Stories.swift` (`_internal_editStoryPrivacy`).
2. **Защита канала (`Auto-Ban Guard`)**:
   - Автоматический бан участников по стоп-правилам в `TelegramCore/Sources/TelegramEngine/Peers/ChannelBlacklist.swift` (`_internal_updateChannelMemberBannedRights` -> `channels.editBanned`).
3. **Огоньки в чатах (`Chat Streaks` 🔥N)**:
   - Локальный счётчик ежедневной активности по паре `PeerId + день` в `SolarGramCore`, отображение бейджа в `ChatListUI/Sources/Node/ChatListItem.swift`.
4. **Радар активности и профилей**:
   - Журналирование смен статуса, био и просмотров профилей/реакций канала в `SolarActivityStore`.
5. **Экстренный PIN (`Duress Mode`) и скрытые чаты**:
   - Интеграция второго пароля в `PasscodeCore/Sources/Passcode.swift` и фильтрация скрытых диалогов в `ChatList.swift`.
