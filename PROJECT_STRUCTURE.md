# Ozon Tracker · путеводитель по проекту и технический аудит

Ветка `beta` · [исходный снимок a633037](https://github.com/wu1her/OzonTracker.Api/tree/a6330378131f6724eac884b9437790a145acfaf9) · 24 декабря 2026 г. Номера строк относятся к этому снимку. До добавления документа в Git было 86 файлов. Документ описывает локальную демоверсию. В разделах 1–6 зафиксировано текущее устройство, а в 7–9 — оценка и предложения.

**Как объяснить на собеседовании.** React хранит состояние интерфейса и обращается по HTTP к одному ASP.NET Core API. Контроллеры принимают DTO, получают зависимости через DI и вызывают репозитории. Репозитории выполняют параметризованный SQL через Microsoft.Data.SqlClient. Каталог общий, а выбор товаров, история после добавления, целевые цены и уведомления привязаны к аккаунту. График строится в браузере из массива срезов. Фонового сбора цен с Ozon нет.

**Маршрут первого чтения.** [Запуск](README.md) → [композиция сервера](Program.cs) → [товарный контроллер](Controllers/ProductsController.cs) → [SQL](Services/SqlProductRepository.cs) → [схема](Database/setup.sql) → [HTTP-клиент](ClientApp/src/api/productsApi.ts) → [Dashboard](ClientApp/src/App.tsx#L1477). Для поиска операции используйте [карту API](#api-map), для выбора следующего изменения — [план](#roadmap).

## 1. Состав и полное дерево

- `OzonTracker.Api.slnx` содержит единственный проект `OzonTracker.Api.csproj` в корне. Controllers, Contracts, Services, Models и Utilities компилируются вместе. Отдельных сборок Application, Infrastructure, Worker или Tests нет.
- `ClientApp` — самостоятельный npm-пакет. В разработке Vite на localhost:5173 обращается к API на localhost:5080. В Docker сборка клиента попадает в wwwroot, браузер обращается к одному адресу localhost:5180. Статика доступна до проверки авторизации API.
- `Database` — T-SQL и подготовка базы, `scripts` — внешние проверки. В Compose db хранит SQL Server, init выполняется разово при запуске, app обслуживает сайт и API. База Windows и том SQL в Docker независимы.

Дерево включает этот файл. Сгенерированные каталоги, локальные ключи и тома вне Git не показаны.

```text
OzonTracker.Api/
├── .dockerignore
├── .gitattributes
├── .gitignore
├── ClientApp/
│   ├── .env.development
│   ├── .gitignore
│   ├── .oxlintrc.json
│   ├── README.md
│   ├── index.html
│   ├── package-lock.json
│   ├── package.json
│   ├── public/
│   │   ├── favicon.svg
│   │   └── icons.svg
│   ├── src/
│   │   ├── AccountPages.css
│   │   ├── AccountPages.tsx
│   │   ├── AnalyticsChart.css
│   │   ├── AnalyticsChart.tsx
│   │   ├── App.css
│   │   ├── App.tsx
│   │   ├── AuthPage.tsx
│   │   ├── DemoData.tsx
│   │   ├── Tracking.css
│   │   ├── TrackingPages.tsx
│   │   ├── api/
│   │   │   ├── authApi.ts
│   │   │   ├── client.ts
│   │   │   ├── productsApi.ts
│   │   │   ├── profileApi.ts
│   │   │   └── trackingApi.ts
│   │   ├── assets/
│   │   │   ├── hero.png
│   │   │   ├── react.svg
│   │   │   └── vite.svg
│   │   ├── chartData.ts
│   │   ├── index.css
│   │   ├── main.tsx
│   │   └── models/
│   │       ├── Notification.ts
│   │       ├── Product.ts
│   │       └── Profile.ts
│   ├── tsconfig.app.json
│   ├── tsconfig.json
│   ├── tsconfig.node.json
│   └── vite.config.ts
├── Contracts/
│   ├── AccountRequests.cs
│   ├── AddProductRequest.cs
│   └── ProfileRequests.cs
├── Controllers/
│   ├── AuthController.cs
│   ├── CatalogController.cs
│   ├── ChatController.cs
│   ├── DemoController.cs
│   ├── ExportController.cs
│   ├── NotificationsController.cs
│   ├── ProductsController.cs
│   └── ProfileController.cs
├── Data/
│   └── products.json
├── Database/
│   ├── accounts.sql
│   ├── demo-queries.sql
│   ├── docker-init.sh
│   ├── docker-user.sql
│   ├── profile.sql
│   └── setup.sql
├── Dockerfile
├── Models/
│   ├── Account.cs
│   ├── DemoProfile.cs
│   ├── Product.cs
│   └── ProductSnapshot.cs
├── OzonTracker.Api.csproj
├── OzonTracker.Api.http
├── OzonTracker.Api.slnx
├── PROJECT_STRUCTURE.md
├── Program.cs
├── Properties/
│   └── launchSettings.json
├── README.md
├── Services/
│   ├── CurrentAccount.cs
│   ├── DemoAssistant.cs
│   ├── IProductRepository.cs
│   ├── SqlAccountRepository.cs
│   ├── SqlNotificationRepository.cs
│   ├── SqlProductRepository.cs
│   └── SqlProfileRepository.cs
├── Start.cmd
├── Stop.cmd
├── Utilities/
│   └── OzonProductIdParser.cs
├── appsettings.Development.json
├── appsettings.json
├── compose.yaml
└── scripts/
    ├── Profile-Smoke-Test.ps1
    ├── Smoke-Test.ps1
    ├── account-workflow.test.mjs
    └── chart-data.test.mjs
```

## 2. Справочник файлов

Пути относительны корню. В последней колонке слева обычно указан вызывающий код, справа — зависимость. У ресурсов и конфигураций вместо методов приведены точки применения.

### Решение и запуск

| Файл | Расположение | Назначение | Основные функции и методы | С чем взаимодействует |
|---|---|---|---|---|
| [OzonTracker.Api.slnx](OzonTracker.Api.slnx) | `./` | Решение | Один Project Path | IDE → OzonTracker.Api.csproj |
| [OzonTracker.Api.csproj](OzonTracker.Api.csproj) | `./` | Проект ASP.NET Core | Целевая платформа, nullable, implicit usings, ссылки NuGet | slnx, dotnet, Dockerfile |
| [Program.cs](Program.cs) | `./` | Композиция приложения | Регистрация DI, cookie, защиты данных, CORS и лимитов, обработка ошибок, статика и MapControllers | Хост → все контроллеры и репозитории |
| [launchSettings.json](Properties/launchSettings.json) | `Properties/` | Профиль локального запуска | http задаёт адрес и Development, браузер открывает api/products | dotnet run, IDE |
| [appsettings.Development.json](appsettings.Development.json) | `./` | Настройки разработки | Переопределяет уровни журналирования | Хост Development |
| [appsettings.json](appsettings.json) | `./` | Основные настройки | ConnectionStrings:OzonTracker, Demo:Enabled, Logging, AllowedHosts | Program, DemoController, SQL-репозитории, Compose переопределяет подключение |
| [Dockerfile](Dockerfile) | `./` | Сборка образа | ui запускает npm ci и build, publish собирает API, финальный слой получает wwwroot | Compose → Node, SDK и ASP.NET runtime |
| [compose.yaml](compose.yaml) | `./` | Оркестрация | db с healthcheck, одноразовый init, app после успешной подготовки, тома SQL и ключей | Start.cmd, Dockerfile, docker-init.sh |
| [Start.cmd](Start.cmd) | `./` | Запуск Windows | Проверяет Docker, подготавливает docker.env, выполняет compose up и ждёт HTTP-ответ | Docker Desktop → Compose → браузер |
| [Stop.cmd](Stop.cmd) | `./` | Остановка Windows | compose stop сохраняет тома | Использует тот же docker.env |
| [.dockerignore](.dockerignore) | `./` | Ограничивает контекст сборки | Правила включения исходников и исключения локальных каталогов | Dockerfile |
| [.gitattributes](.gitattributes) | `./` | Политика Git | Нормализация текста, CRLF для cmd, LF для sh | Windows и Linux, docker-init.sh |
| [.gitignore](.gitignore) | `./` | Исключения Git | Игнорирует артефакты IDE и .local | Visual Studio, ключи Program.cs |
| [README.md](README.md) | `./` | Инструкции | Запуск, сценарии демонстрации, тесты и ограничения | Разработчик → Docker, SQL, scripts |
| [OzonTracker.Api.http](OzonTracker.Api.http) | `./` | Примеры HTTP | Запросы входа, товаров, сценариев и уведомлений | HTTP-клиент IDE → API, требуется сессия |
| [PROJECT_STRUCTURE.md](PROJECT_STRUCTURE.md) | `./` | Этот справочник | Структура, маршруты, аудит, план | Код и тесты снимка |

### Контракты и модели

| Файл | Расположение | Назначение | Основные функции и методы | С чем взаимодействует |
|---|---|---|---|---|
| [AccountRequests.cs](Contracts/AccountRequests.cs) | `Contracts/` | Входные DTO нескольких областей | RegisterRequest и LoginRequest валидируют данные входа. ProductPreferencesRequest передаёт флаг и цель, ScenarioRequest ограничивает варианты, RefreshSettingsRequest задаёт 5–1440 минут и два флага | Auth, Products, Demo, Profile → SQL-репозитории |
| [AddProductRequest.cs](Contracts/AddProductRequest.cs) | `Contracts/` | Запрос отслеживания | AddProductRequest.Value принимает строку с артикулом или ссылкой | ProductsController → OzonProductIdParser |
| [ProfileRequests.cs](Contracts/ProfileRequests.cs) | `Contracts/` | Анкета и чат | UpdateProfileRequest, LinkEmailRequest, ChangeSubscriptionRequest и SendChatRequest описывают входные поля и ограничения | ProfileController, ChatController → SqlProfileRepository |
| [Account.cs](Models/Account.cs) | `Models/` | Учётные данные и ответы | Account содержит PasswordHash, AccountInfo только Id и Email. PriceNotification и NotificationInbox задают уведомления | SqlAccountRepository, AuthController, SqlNotificationRepository ↔ authApi и Notification.ts |
| [DemoProfile.cs](Models/DemoProfile.cs) | `Models/` | Данные кабинета | DemoProfile разделяет LoginEmail и Email. ProfileAvatar переносит байты и MIME, ChatMessage содержит роль и текст | SqlProfileRepository → Profile, Chat → Profile.ts |
| [Product.cs](Models/Product.cs) | `Models/` | Карточка товара | Product объединяет описание, последнюю цену, счётчики, избранное, цель и History | SqlProductRepository → контроллеры, DemoAssistant ↔ Product.ts |
| [ProductSnapshot.cs](Models/ProductSnapshot.cs) | `Models/` | Срез наблюдений | ProductSnapshot хранит Id, CapturedAt, цены, Stocks, SoldUnits, Rating, ReviewCount | Product.History → chartData, SnapshotTable |

### Контроллеры

| Файл | Расположение | Назначение | Основные функции и методы | С чем взаимодействует |
|---|---|---|---|---|
| [AuthController.cs](Controllers/AuthController.cs) | `Controllers/` | Сеанс и выдача cookie | Регистрация, проверка пароля, SignIn формирует claims, me читает их, выход очищает cookie. `Register`, `Login`, `Me`, `Logout` | authApi → SqlAccountRepository, HttpContext |
| [CatalogController.cs](Controllers/CatalogController.cs) | `Controllers/` | Доступные товары | Get возвращает товары вне личного отслеживания. `Get` | productsApi → IProductRepository |
| [ChatController.cs](Controllers/ChatController.cs) | `Controllers/` | Демочат Pro | Чтение, отправка и очистка. Send проверяет тариф, формирует и сохраняет ответ. `Get`, `Send`, `Clear` | profileApi → SqlProfileRepository, IProductRepository, DemoAssistant |
| [DemoController.cs](Controllers/DemoController.cs) | `Controllers/` | Изменение демоданных | Simulate и Scenario проверяют Demo:Enabled, запускают расчёт, возвращают updatedProducts. `Simulate`, `Scenario` | DemoControls → IProductRepository |
| [ExportController.cs](Controllers/ExportController.cs) | `Controllers/` | Выгрузка CSV | Get проверяет Plus/Pro, Cell экранирует текст. Формирует файл с BOM и разделителем ;. `Get` | profileApi → SqlProfileRepository, IProductRepository |
| [NotificationsController.cs](Controllers/NotificationsController.cs) | `Controllers/` | Входящие | Чтение и отметки одного или всех уведомлений. `Get`, `ReadAll`, `Read` | trackingApi → SqlNotificationRepository |
| [ProductsController.cs](Controllers/ProductsController.cs) | `Controllers/` | Личный список товаров | Чтение, разбор артикула, добавление, снятие и сохранение настроек. Сопоставляет TrackingResult со статусом HTTP. `GetAll`, `GetById`, `Add`, `Delete`, `Preferences` | productsApi и trackingApi → парсер, IProductRepository |
| [ProfileController.cs](Controllers/ProfileController.cs) | `Controllers/` | Профиль и настройки | Анкета, контакт, тариф, настройки. UploadAvatar проверяет размер до 2 МиБ и сигнатуру PNG/JPEG/WebP. `Get`, `Update`, `LinkEmail`, `UnlinkEmail`, `ChangeSubscription`, `GetAvatar`, `UploadAvatar`, `DeleteAvatar`, `Settings` | profileApi и trackingApi → SqlProfileRepository |

### Сервисы и доступ к данным

| Файл | Расположение | Назначение | Основные функции и методы | С чем взаимодействует |
|---|---|---|---|---|
| [CurrentAccount.cs](Services/CurrentAccount.cs) | `Services/` | Контекст аккаунта | CurrentAccount.Id извлекает NameIdentifier текущего запроса | IHttpContextAccessor → репозитории товаров, профиля, уведомлений |
| [DemoAssistant.cs](Services/DemoAssistant.cs) | `Services/` | Шаблонный ответ | DemoAssistant.Reply разбирает тему сообщения и считает сводку, остатки, снижение цен и продажи | ChatController → коллекция Product без сетевого вызова |
| [IProductRepository.cs](Services/IProductRepository.cs) | `Services/` | Контракт работы с товарами | TrackingResult различает успех, отсутствие и дубликат. Методы чтения и записи перечислены в карте API | Products, Catalog, Demo, Chat, Export → SqlProductRepository через DI |
| [SqlAccountRepository.cs](Services/SqlAccountRepository.cs) | `Services/` | Регистрация и проверка | Normalize, FindAsync, RegisterAsync, Verify. Создаёт аккаунт, профиль и стартовую историю в транзакции | AuthController → IPasswordHasher, Accounts и связанные таблицы |
| [SqlNotificationRepository.cs](Services/SqlNotificationRepository.cs) | `Services/` | Хранилище входящих | GetAsync читает два результата, ReadAsync ставит время через COALESCE | NotificationsController → CurrentAccount, PriceNotifications, Products |
| [SqlProductRepository.cs](Services/SqlProductRepository.cs) | `Services/` | Чтение и изменение товаров | ReadAsync собирает модели, BeginAsync сериализует записи аккаунта, TrackAsync и DeleteAsync меняют отслеживание, SetPreferencesAsync и SimulateAsync вызывают AlertAsync | IProductRepository → CurrentAccount, SqlClient, таблицы каталога, срезов и целей |
| [SqlProfileRepository.cs](Services/SqlProfileRepository.cs) | `Services/` | Кабинет и чат | GetAsync читает профиль, UpdateColumnsAsync обновляет и перечитывает его. GetAvatarAsync получает файл. ChatAsync проверяет тариф в транзакции и работает с последними 100 сообщениями | Profile, Chat, Export → CurrentAccount, Accounts, AccountProfiles, AccountChatMessages |
| [OzonProductIdParser.cs](Utilities/OzonProductIdParser.cs) | `Utilities/` | Разбор артикула | TryParse принимает положительное число, число в конце пути URI или последнюю длинную группу цифр. Только разбор строки | ProductsController.Add → GeneratedRegex, Uri |

### SQL и данные

| Файл | Расположение | Назначение | Основные функции и методы | С чем взаимодействует |
|---|---|---|---|---|
| [products.json](Data/products.json) | `Data/` | Сохранённый пример данных | JSON со старыми записями товаров | В активном Program.cs и репозиториях читателя нет |
| [accounts.sql](Database/accounts.sql) | `Database/` | Обновление схемы аккаунтов | Создаёт недостающие группы таблиц профиля и аккаунтов, добавляет настройки | SQL Server, пересекается с setup.sql |
| [demo-queries.sql](Database/demo-queries.sql) | `Database/` | Проверка данных вручную | SELECT по аккаунтам и состоянию отслеживания, подставить свой AccountId | SSMS → таблицы демобазы |
| [docker-init.sh](Database/docker-init.sh) | `Database/` | Подготовка Docker | sqlcmd выполняет setup, затем docker-user и контрольный SELECT под tracker_app | compose.yaml → SQL Server |
| [docker-user.sql](Database/docker-user.sql) | `Database/` | Права приложения | Создаёт логин и пользователя при отсутствии, выдаёт права на данные схемы dbo | docker-init.sh → OzonTrackerDemo |
| [profile.sql](Database/profile.sql) | `Database/` | Отдельный скрипт прежнего профиля | UserProfiles, ChatMessages и исходная строка профиля | Дублируется в accounts.sql и setup.sql |
| [setup.sql](Database/setup.sql) | `Database/` | Полная установка и начальное заполнение | Схема, индексы, участки с транзакциями, генерация срезов, выдача новых SKU аккаунтам | SSMS или docker-init.sh → все репозитории |

### Компоненты и вычисления

| Файл | Расположение | Назначение | Основные функции и методы | С чем взаимодействует |
|---|---|---|---|---|
| [main.tsx](ClientApp/src/main.tsx) | `ClientApp/src/` | Точка входа | Монтирует App через React DOM | index.html → App.tsx |
| [App.tsx](ClientApp/src/App.tsx) | `ClientApp/src/` | Корень интерфейса и координация данных | App проверяет сессию. Dashboard управляет страницей, таймерами, выбором и обновлениями. Разбор ниже | main.tsx → все группы страниц и api/* |
| [AuthPage.tsx](ClientApp/src/AuthPage.tsx) | `ClientApp/src/` | Форма входа и регистрации | AuthPage.submit собирает тело и передаёт Account в onAuthenticated | App → authApi.ts, Tracking.css |
| [AccountPages.tsx](ClientApp/src/AccountPages.tsx) | `ClientApp/src/` | Интерфейс аккаунта | ProfilePage: update, chooseAvatar, submitProfile. ProfileAvatar показывает фото. SubscriptionsPage: select, download. ChatPage: send, clear | Dashboard → profileApi.ts → профиль, чат и CSV |
| [DemoData.tsx](ClientApp/src/DemoData.tsx) | `ClientApp/src/` | Выбор товара и демосценарии | DemoControls загружает каталог, add передаёт выбор, simulate запускает сценарий и onRefresh. SnapshotTable выводит срезы. Реэкспорт PriceChart | App → productsApi, trackingApi, AnalyticsChart |
| [TrackingPages.tsx](ClientApp/src/TrackingPages.tsx) | `ClientApp/src/` | Управление отслеживанием | ProductTools.save отправляет предпочтения, ComparisonPage сводит выбранные товары, NotificationList и NotificationsPage выводят входящие | Dashboard → trackingApi, AnalyticsChart, callback onUpdated |
| [AnalyticsChart.tsx](ClientApp/src/AnalyticsChart.tsx) | `ClientApp/src/` | Отрисовка временных рядов | PriceChart оборачивает один ряд. AnalyticsChart принимает ChartSource[], строит линии SVG, сравнение и подсказки, preset выбирает период | Карточка, статистика и ComparisonPage → chartData.ts |
| [chartData.ts](ClientApp/src/chartData.ts) | `ClientApp/src/` | Чистые расчёты графика | latestChartDay определяет конец, periodBuckets группирует срезы, metricValue считает значение, precedingPeriod сдвигает окно, valueSummary считает минимум, максимум и изменение | AnalyticsChart, chart-data.test.mjs → ProductSnapshot |

### HTTP и клиентские модели

| Файл | Расположение | Назначение | Основные функции и методы | С чем взаимодействует |
|---|---|---|---|---|
| [authApi.ts](ClientApp/src/api/authApi.ts) | `ClientApp/src/api/` | Сессия | Account, authRequest выбирает GET или POST, logout завершает сессию. `authRequest`, `logout` | App и AuthPage → fetch, apiBase, AuthController |
| [client.ts](ClientApp/src/api/client.ts) | `ClientApp/src/api/` | Общий транспорт | apiBase определяет адрес, apiFetch добавляет cookie и событие session-expired при 401, checked разбирает ошибки, json сериализует тело и ответ. `apiBase`, `apiFetch`, `checked`, `json` | productsApi, profileApi, trackingApi, App слушает событие |
| [productsApi.ts](ClientApp/src/api/productsApi.ts) | `ClientApp/src/api/` | Запросы товаров | Обёртки списка, добавления, удаления, каталога и простой симуляции. getErrorMessage читает ошибку. `getProducts`, `addProduct`, `deleteProduct`, `getCatalog`, `simulateChanges` | Dashboard, DemoControls → client.ts → Products, Catalog, Demo |
| [profileApi.ts](ClientApp/src/api/profileApi.ts) | `ClientApp/src/api/` | Кабинет и смежные операции | Чтение и запись анкеты, почта, тариф, FormData для фото, чат и скачивание CSV. `avatarAddress`, `getProfile`, `saveProfile`, `linkEmail`, `unlinkEmail`, `changeSubscription`, `removeAvatar`, `uploadAvatar`, `getChat`, `sendChat`, `clearChat`, `exportProducts` | Dashboard, AccountPages → client.ts → Profile, Chat, Export |
| [trackingApi.ts](ClientApp/src/api/trackingApi.ts) | `ClientApp/src/api/` | Предпочтения и входящие | Отправка пары избранное/цель, чтение уведомлений, демосценарий, настройки интервала. `setPreferences`, `getNotifications`, `readNotification`, `readAllNotifications`, `runScenario`, `saveRefresh` | Dashboard, ProductTools, DemoControls → client.ts → Products, Notifications, Demo, Profile |
| [Notification.ts](ClientApp/src/models/Notification.ts) | `ClientApp/src/models/` | Контракт входящих | PriceNotification и NotificationInbox задают элементы и счётчик | trackingApi, TrackingPages ↔ Models/Account.cs |
| [Product.ts](ClientApp/src/models/Product.ts) | `ClientApp/src/models/` | Контракт карточки | Product содержит history из ProductSnapshot, внутренний id и внешний ozonProductId | productsApi, графики и страницы ↔ Models/Product*.cs |
| [Profile.ts](ClientApp/src/models/Profile.ts) | `ClientApp/src/models/` | Типы кабинета | Subscription, DemoProfile, ChatMessage | profileApi, AccountPages ↔ Models/DemoProfile.cs |

### Стили и ресурсы

| Файл | Расположение | Назначение | Основные функции и методы | С чем взаимодействует |
|---|---|---|---|---|
| [AccountPages.css](ClientApp/src/AccountPages.css) | `ClientApp/src/` | Оформление кабинета | Профиль, подписки, чат | AccountPages.tsx |
| [AnalyticsChart.css](ClientApp/src/AnalyticsChart.css) | `ClientApp/src/` | Оформление аналитики | Оси, сетка, подсказки, выбор показателя | AnalyticsChart.tsx |
| [App.css](ClientApp/src/App.css) | `ClientApp/src/` | Оболочка и страницы | Панели, таблицы, темы, адаптивность | App.tsx, index.css |
| [Tracking.css](ClientApp/src/Tracking.css) | `ClientApp/src/` | Стили отслеживания | Авторизация, сравнение, настройки товара и уведомления | TrackingPages.tsx, AuthPage.tsx |
| [index.css](ClientApp/src/index.css) | `ClientApp/src/` | Базовые стили | Общие правила страницы | main.tsx |
| [favicon.svg](ClientApp/public/favicon.svg) | `ClientApp/public/` | Иконка вкладки | Статический SVG | index.html |
| [icons.svg](ClientApp/public/icons.svg) | `ClientApp/public/` | Набор иконок | Статический SVG-спрайт | public, Vite |
| [hero.png](ClientApp/src/assets/hero.png) | `ClientApp/src/assets/` | Растровый ресурс | PNG, исполняемой логики нет | Каталог src/assets |
| [react.svg](ClientApp/src/assets/react.svg) | `ClientApp/src/assets/` | Ресурс React | SVG, исполняемой логики нет | Каталог src/assets |
| [vite.svg](ClientApp/src/assets/vite.svg) | `ClientApp/src/assets/` | Ресурс Vite | SVG, исполняемой логики нет | Каталог src/assets |

### Настройки клиента

| Файл | Расположение | Назначение | Основные функции и методы | С чем взаимодействует |
|---|---|---|---|---|
| [.env.development](ClientApp/.env.development) | `ClientApp/` | Адрес API при разработке | VITE_API_URL указывает на localhost:5080 | Vite → client.ts |
| [.gitignore](ClientApp/.gitignore) | `ClientApp/` | Исключения клиента | node_modules, dist и локальные файлы | npm, Vite |
| [.oxlintrc.json](ClientApp/.oxlintrc.json) | `ClientApp/` | Правила Oxlint | Плагины React, TypeScript, Oxc | npm run lint |
| [README.md](ClientApp/README.md) | `ClientApp/` | Справка шаблона Vite | Обзор инструментов, не инструкция к серверу | Корневой README.md содержит запуск проекта |
| [index.html](ClientApp/index.html) | `ClientApp/` | HTML-оболочка | Корневой DOM-узел и входной модуль | Vite → main.tsx, favicon.svg |
| [package-lock.json](ClientApp/package-lock.json) | `ClientApp/` | Воспроизводимая установка | Фиксирует дерево пакетов и платформенные сборки | npm ci, Dockerfile |
| [package.json](ClientApp/package.json) | `ClientApp/` | Манифест клиента | dev, build (tsc -b и vite build), lint, preview | npm, tsconfig.json, Vite |
| [tsconfig.app.json](ClientApp/tsconfig.app.json) | `ClientApp/` | Настройки клиентского TS | Проверка src и JSX | tsc -b |
| [tsconfig.json](ClientApp/tsconfig.json) | `ClientApp/` | Корень проектов TS | Ссылки на app и node | package.json → два tsconfig |
| [tsconfig.node.json](ClientApp/tsconfig.node.json) | `ClientApp/` | Настройки инструментов | Проверка vite.config.ts | tsc -b |
| [vite.config.ts](ClientApp/vite.config.ts) | `ClientApp/` | Сборщик | defineConfig подключает React | Vite → index.html |

### Проверки

| Файл | Расположение | Назначение | Основные функции и методы | С чем взаимодействует |
|---|---|---|---|---|
| [Profile-Smoke-Test.ps1](scripts/Profile-Smoke-Test.ps1) | `scripts/` | Проверка кабинета | Request, Assert, Upload проверяют форму, почту, аватар, тарифы, чат и CSV | PowerShell → запущенный API и тестовая БД |
| [Smoke-Test.ps1](scripts/Smoke-Test.ps1) | `scripts/` | Проверка товаров | Request, Assert проверяют каталог, ошибки, изменение и восстановление истории | PowerShell → Auth, Products, Catalog, Demo |
| [account-workflow.test.mjs](scripts/account-workflow.test.mjs) | `scripts/` | Сценарий двух аккаунтов | client поддерживает cookie. Проверяет изоляцию, настройки, уведомления, повторный вход, тарифы | node:test → работающий HTTP API |
| [chart-data.test.mjs](scripts/chart-data.test.mjs) | `scripts/` | Проверка расчётов | point создаёт данные. Тесты периодов, пропусков, продаж и устаревшей истории | node:test → chartData.ts без сервера |

### Как читать App.tsx

| Строки | Роль | Граница ответственности |
|---|---|---|
| 124–533 | formatMoney, formatDate, getInitialTheme, Sidebar, Topbar, PageHeader, MetricCard, EmptyState, Toast, ConfirmDialog | Форматирование, навигация, уведомления и диалоги |
| 534–901 | ProductsPage | Представление списка, обработка формы, выбор, действия через callbacks и DemoControls |
| 902–1195 | ProductDetailsPage.renderTabContent, StatisticsPage | Выбирают товар и метрику для PriceChart, отображают SnapshotTable |
| 1196–1476 | HistoryPage, SettingsPage, AboutPage | Лента из history, локальная форма настроек, информация |
| 1477–1917 | Dashboard | loadInbox, loadProfile, loadProducts, handleAddProduct, handleDeleteProduct, applyProduct, favorite, toggleCompare, openNotification, readAll, saveSettings, signOut, renderPage. Хранит продукты и выбранный объект, синхронизирует данные, тему и страницы |
| 1918 и далее | App | Проверяет me, слушает session-expired. Показывает ожидание, AuthPage или Dashboard с ключом аккаунта |

<a id="api-map"></a>
## 3. Карта API

Шаблоны собраны из Route и Http-атрибутов. `:long` — ограничение маршрута, в адрес подставляется число. Например, `GET /api/products/195665051`. Артикул не равен GUID записи. У уведомления id обозначает само уведомление.

Вход и регистрация анонимны, ограничены политикой auth (30 запросов в минуту на IP, ответ 429). Остальные действия требуют cookie по умолчанию. Обычный успешный ответ — 200. Возможны 400 при валидации, 401 без сессии, 403 при недостаточном тарифе, 503 при перехваченном SqlException и 500 для других необработанных ошибок. Формы ошибок различаются. Оба демомаршрута отвечают 404 при отключении Demo:Enabled.

| HTTP-метод | URL | Контроллер | Назначение | Используемый сервис | Работа с БД |
|---|---|---|---|---|---|
| POST | `/api/auth/register` | [AuthController.Register](Controllers/AuthController.cs#L26) | RegisterRequest → AccountInfo и cookie, 200 или 409 | SqlAccountRepository.RegisterAsync → SignIn | Проверка уникальности, INSERT Accounts, AccountProfiles, AccountProducts, AccountSnapshots, первый чат |
| POST | `/api/auth/login` | [AuthController.Login](Controllers/AuthController.cs#L34) | LoginRequest → AccountInfo и cookie, 200 или 401 | SqlAccountRepository.FindAsync, Verify → SignIn | Accounts по NormalizedEmail |
| GET | `/api/auth/me` | [AuthController.Me](Controllers/AuthController.cs#L43) | Текущий AccountInfo из claims | ControllerBase.User | Без SQL |
| POST | `/api/auth/logout` | [AuthController.Logout](Controllers/AuthController.cs#L46) | Завершить сеанс, 204 | HttpContext.SignOutAsync | Без SQL |
| GET | `/api/catalog` | [CatalogController.Get](Controllers/CatalogController.cs#L10) | Товары вне списка с историей | IProductRepository.GetCatalogAsync | Products минус отслеживаемые, личные либо исходные срезы |
| GET | `/api/chat` | [ChatController.Get](Controllers/ChatController.cs#L13) | Переписка Pro | SqlProfileRepository.GetChatAsync | Блокировка AccountProfiles, 100 последних AccountChatMessages |
| POST | `/api/chat` | [ChatController.Send](Controllers/ChatController.cs#L20) | SendChatRequest → переписка Pro | SqlProfileRepository.GetAsync, IProductRepository.GetAllAsync, DemoAssistant.Reply, AddChatAsync профиля | Чтение профиля и товаров, INSERT пары сообщений, повторное чтение |
| DELETE | `/api/chat` | [ChatController.Clear](Controllers/ChatController.cs#L30) | Очистить чат Pro, 204 | SqlProfileRepository.ClearChatAsync | DELETE сообщений аккаунта, затем чтение |
| POST | `/api/demo/simulate` | [DemoController.Simulate](Controllers/DemoController.cs#L11) | Изменить все отслеживаемые товары, режим random | IProductRepository.SimulateAsync | INSERT AccountSnapshots, расчёт целей и уведомлений |
| POST | `/api/demo/scenario` | [DemoController.Scenario](Controllers/DemoController.cs#L19) | ScenarioRequest для одного или всех, 404 при неизвестном выбранном товаре | IProductRepository.SimulateAsync | Те же операции с фильтром SKU |
| GET | `/api/products/export` | [ExportController.Get](Controllers/ExportController.cs#L12) | Скачать ozon-products.csv, Plus или Pro | SqlProfileRepository.GetAsync, IProductRepository.GetAllAsync | Профиль, список и вся история, в CSV только текущие значения |
| GET | `/api/notifications` | [NotificationsController.Get](Controllers/NotificationsController.cs#L9) | NotificationInbox | SqlNotificationRepository.GetAsync | TOP 100 PriceNotifications с Products и COUNT непрочитанных по всему аккаунту |
| POST | `/api/notifications/read-all` | [NotificationsController.ReadAll](Controllers/NotificationsController.cs#L10) | Отметить все, 204 | SqlNotificationRepository.ReadAsync(null, ct) | UPDATE ReadAt для аккаунта |
| POST | `/api/notifications/{id:long}/read` | [NotificationsController.Read](Controllers/NotificationsController.cs#L11) | Отметить одно, 204 или 404 | SqlNotificationRepository.ReadAsync(id, ct) | UPDATE по AccountId и Id |
| GET | `/api/products` | [ProductsController.GetAll](Controllers/ProductsController.cs#L12) | Личный список Product[] | IProductRepository.GetAllAsync | Products и AccountProducts, срезы списком |
| GET | `/api/products/{ozonProductId:long}` | [ProductsController.GetById](Controllers/ProductsController.cs#L16) | Один отслеживаемый Product, 404 при отсутствии | IProductRepository.GetByOzonIdAsync | Тот же запрос с фильтром OzonProductId |
| POST | `/api/products` | [ProductsController.Add](Controllers/ProductsController.cs#L23) | AddProductRequest → 201 с Location и товаром, 400/404/409 | OzonProductIdParser.TryParse, IProductRepository.TrackAsync, GetByOzonIdAsync | INSERT или UPDATE AccountProducts, копия срезов при отсутствии, повторный SELECT |
| DELETE | `/api/products/{ozonProductId:long}` | [ProductsController.Delete](Controllers/ProductsController.cs#L39) | Снять с отслеживания, 204 или 404 | IProductRepository.DeleteAsync | UPDATE IsTracked=0, история остаётся |
| PUT | `/api/products/{ozonProductId:long}/preferences` | [ProductsController.Preferences](Controllers/ProductsController.cs#L44) | ProductPreferencesRequest → Product или 404 | IProductRepository.SetPreferencesAsync, GetByOzonIdAsync | UPDATE избранного и цели, AlertAsync, перечитывание товара |
| GET | `/api/profile` | [ProfileController.Get](Controllers/ProfileController.cs#L11) | Профиль, настройки и URL фото | SqlProfileRepository.GetAsync | AccountProfiles и email входа из Accounts |
| PUT | `/api/profile` | [ProfileController.Update](Controllers/ProfileController.cs#L14) | UpdateProfileRequest → профиль | SqlProfileRepository.UpdateAsync | UPDATE полей анкеты и SELECT |
| PUT | `/api/profile/email` | [ProfileController.LinkEmail](Controllers/ProfileController.cs#L22) | LinkEmailRequest → профиль | SqlProfileRepository.SetEmailAsync | UPDATE контактной почты и SELECT |
| DELETE | `/api/profile/email` | [ProfileController.UnlinkEmail](Controllers/ProfileController.cs#L26) | Отвязать контакт → профиль | SqlProfileRepository.SetEmailAsync(null, ct) | Email=NULL и SELECT |
| PUT | `/api/profile/subscription` | [ProfileController.ChangeSubscription](Controllers/ProfileController.cs#L29) | ChangeSubscriptionRequest → профиль | SqlProfileRepository.SetSubscriptionAsync | UPDATE Subscription и SELECT |
| GET | `/api/profile/avatar` | [ProfileController.GetAvatar](Controllers/ProfileController.cs#L33) | Байты изображения либо 404 | SqlProfileRepository.GetAvatarAsync | SELECT AvatarData и AvatarContentType |
| POST | `/api/profile/avatar` | [ProfileController.UploadAvatar](Controllers/ProfileController.cs#L43) | multipart/form-data, поле file → профиль | SqlProfileRepository.SetAvatarAsync | UPDATE байтов и MIME, затем SELECT профиля |
| DELETE | `/api/profile/avatar` | [ProfileController.DeleteAvatar](Controllers/ProfileController.cs#L59) | Убрать фото → профиль | SqlProfileRepository.SetAvatarAsync | Оба поля фото в NULL и SELECT |
| PUT | `/api/profile/settings` | [ProfileController.Settings](Controllers/ProfileController.cs#L62) | RefreshSettingsRequest → профиль | SqlProfileRepository.SetSettingsAsync | UPDATE RefreshMinutes, NotificationsEnabled, CompactTable и SELECT |

### Как оценивать маршруты

- **Пересечение** — POST simulate эквивалентен scenario с random без артикула. Оба нужны текущему клиенту, простой вариант вызывается и в Smoke-Test.ps1. Оставить совместимые входы с единым обработчиком. В scenario отсутствие артикула означает весь список, это стоит явно закрепить тестом.
- **Разные выборки** — catalog и products показывают противоположные состояния одной связи. Выигрыш даст разделение запросов чтения, объединение URL не даёт экономии само по себе.
- **Область PUT** — preferences и settings заменяют группу полей целиком. Вызов только с одним полем не является частичным обновлением. Нужен контракт полной замены или явно согласованный формат частичной записи.
- **Команды** — read, read-all, login, logout выражают действия. Это допустимо. Перенос отметки в PATCH затронет trackingApi и тесты без очевидной выгоды. Литеральный export не конфликтует с параметром long.
- **Границы** — ProfileController имеет девять действий, но работа с анкетой и настройками короткая. Сначала изолировать проверку файлов. Сложность чата и CSV лучше убирать из методов, сохраняя адреса.

## 4. Как проходят запросы

Стрелки показывают порядок обработки успешного сценария. Между контроллером и SQL здесь нет обязательного слоя Application Service. Ветвления и поведение при ошибках описаны под схемами.

### 4.1. Список отслеживания

```mermaid
flowchart TD
  N0["Dashboard.loadProducts"]
  N0 --> N1["productsApi.getProducts"]
  N1 --> N2["client.apiFetch"]
  N2 --> N3["ProductsController.GetAll"]
  N3 --> N4["SqlProductRepository.GetAllAsync"]
  N4 --> N5["ReadAsync"]
  N5 --> N6["SQL Server"]
```

App.tsx сохраняет массив, обновляет выбранную карточку и фильтрует сравнение. ProductsPage сортирует и фильтрует локально. Каталог загружается отдельно через DemoData.tsx → getCatalog → CatalogController.Get → ReadAsync(false, null).

### 4.2. Карточка и запрос по артикулу

```mermaid
flowchart TD
  N0["ProductsPage.onOpen"]
  N0 --> N1["Dashboard.setSelectedProduct"]
  N1 --> N2["ProductDetailsPage"]
  N2 --> N3["PriceChart"]
```

При обычном переходе в карточку нового HTTP-запроса нет. Независимый маршрут GET по артикулу из OzonTracker.Api.http и тестов проходит через ProductsController.GetById → GetByOzonIdAsync → ReadAsync(true, id). При добавлении Add вызывает тот же метод репозитория напрямую, без второго HTTP-вызова.

### 4.3. История цен

```mermaid
flowchart TD
  N0["Product.history"]
  N0 --> N1["AnalyticsChart.tsx"]
  N1 --> N2["chartData.periodBuckets"]
  N2 --> N3["metricValue"]
  N3 --> N4["SVG"]
```

Отдельного HTTP-маршрута истории нет. В SqlProductRepository.ReadAsync первый срез при сортировке CapturedAt DESC, Id DESC даёт текущие поля. Reverse разворачивает историю от старых к новым. AnalyticsChart группирует по локальному дню или семидневному интервалу от начала окна. При равном времени побеждает больший Id. Для продаж нужна предыдущая точка, в том числе до начала периода. Пропуск или сброс счётчика не заменяется нулём. HistoryPage отдельно собирает общую ленту из всех массивов. SnapshotTable выводит срезы товара.

### 4.4. Добавление

```mermaid
flowchart TD
  N0["ProductsPage.handleSubmit"]
  N0 --> N1["Dashboard.handleAddProduct"]
  N1 --> N2["productsApi.addProduct"]
  N2 --> N3["ProductsController.Add"]
  N3 --> N4["OzonProductIdParser.TryParse"]
  N4 --> N5["TrackAsync"]
  N5 --> N6["GetByOzonIdAsync"]
  N6 --> N7["HTTP 201"]
```

Второй вход — DemoControls.add. Парсер извлекает артикул, сетевого запроса на маркетплейс нет. TrackAsync ищет Products, создаёт или активирует AccountProducts и копирует исходные срезы только при отсутствии персональных. После фиксации транзакции контроллер отдельно читает товар. Dashboard вставляет его в список.

### 4.5. Удаление из списка

```mermaid
flowchart TD
  N0["ConfirmDialog"]
  N0 --> N1["Dashboard.handleDeleteProduct"]
  N1 --> N2["productsApi.deleteProduct"]
  N2 --> N3["ProductsController.Delete"]
  N3 --> N4["DeleteAsync"]
  N4 --> N5["AccountProducts.IsTracked = 0"]
```

После 204 App.tsx убирает товар из списка, сравнения и открытой карточки. В SQL остаются цель, избранное и история. Повторное отслеживание восстанавливает их. Физическое удаление изменило бы контракт, проверяемый account-workflow.test.mjs.

### 4.6. Избранное и цель

```mermaid
flowchart TD
  N0["ProductTools.save или Dashboard.favorite"]
  N0 --> N1["trackingApi.setPreferences"]
  N1 --> N2["ProductsController.Preferences"]
  N2 --> N3["SetPreferencesAsync"]
  N3 --> N4["AlertAsync"]
  N4 --> N5["GetByOzonIdAsync"]
  N5 --> N6["Dashboard.applyProduct"]
```

Клиент отправляет оба поля. В транзакции обновляются IsFavorite и TargetPrice. При смене цели сбрасывается флаг срабатывания. Сервер проверяет цену уже при записи цели. После ответа обновляются список, открытый товар и входящие.

### 4.7. Сессия

```mermaid
flowchart TD
  N0["AuthPage.submit"]
  N0 --> N1["authApi.authRequest"]
  N1 --> N2["AuthController.Login"]
  N2 --> N3["SqlAccountRepository.FindAsync"]
  N3 --> N4["Verify"]
  N4 --> N5["SignIn"]
  N5 --> N6["Cookie браузера"]
```

При регистрации RegisterAsync нормализует email, хеширует пароль и создаёт данные в Serializable. SignIn возвращает AccountInfo. При перезагрузке App запрашивает me, которое читает claims. CurrentAccount.Id используется при личных SQL-запросах. client.ts при 401 сообщает App об истечении сеанса. AuthController.Logout завершает cookie-сессию.

### 4.8. Обновление и уведомления

```mermaid
flowchart TD
  N0["DemoControls.simulate"]
  N0 --> N1["DemoController"]
  N1 --> N2["SimulateAsync"]
  N2 --> N3["AccountSnapshots"]
  N3 --> N4["AlertAsync"]
  N4 --> N5["PriceNotifications"]
```

Без сценария productsApi.simulateChanges вызывает simulate. С именованным сценарием trackingApi.runScenario вызывает scenario. Изменение срезов и проверка целей фиксируются вместе. Обычная цена ≤ цели при включённых уведомлениях и TargetTriggered=0 создаёт событие. Повторное срабатывание возможно после роста выше цели. Dashboard.loadInbox через trackingApi и NotificationsController читает SqlNotificationRepository при старте, по таймеру каждые 30 секунд и после ряда действий. Отметка прочтения меняет ReadAt. Таймер товаров только читает БД.

### 4.9. Подготовка Docker

```mermaid
flowchart TD
  N0["Start.cmd"]
  N0 --> N1["compose.yaml"]
  N1 --> N2["db healthy"]
  N2 --> N3["init docker-init.sh"]
  N3 --> N4["setup.sql"]
  N4 --> N5["docker-user.sql"]
  N5 --> N6["SELECT от tracker_app"]
  N6 --> N7["app"]
  N7 --> N8["HTTP на 5180"]
```

Start.cmd готовит docker.env вне репозитория, ждёт главную страницу и открывает браузер. init выполняет SQL с остановкой при ошибке. Проверка db выполняется с административной учётной записью, последняя проверка init — с учётной записью приложения. Stop.cmd сохраняет тома. Подробности и команды есть в README.

## 5. Карта зависимостей

```mermaid
flowchart LR
  UI["App и страницы"] --> Auth["authApi"]
  UI --> HTTP["productsApi, profileApi, trackingApi"]
  HTTP --> Client["client.ts"]
  Auth --> AC["AuthController"]
  Client --> PC["Products, Catalog, Demo"]
  Client --> CE["Chat, Export"]
  Client --> PF["ProfileController"]
  Client --> NC["NotificationsController"]
  AC --> AR["SqlAccountRepository"]
  AR --> H["IPasswordHasher"]
  PC --> IP["IProductRepository"]
  CE --> IP
  IP --> PR["SqlProductRepository"]
  CE --> Prof["SqlProfileRepository"]
  PF --> Prof
  NC --> NR["SqlNotificationRepository"]
  PR --> CA["CurrentAccount"]
  NR --> CA
  Prof --> CA
  AR --> DB["SqlClient / SQL Server"]
  PR --> DB
  NR --> DB
  Prof --> DB
  CE -->|только ChatController.Send| DA["DemoAssistant.Reply"]
```

Program.cs регистрирует репозитории и CurrentAccount на время запроса. Для товаров используется интерфейс, для остальных — конкретные классы. DemoAssistant и OzonProductIdParser статические. authApi берёт apiBase из client.ts, но сам выполняет fetch. Остальные обёртки используют apiFetch или checked/json. В профиле сервер принимает multipart, в CSV и фото возвращает файл. Такие ответы нельзя безусловно читать как JSON.

### Где хранятся данные и правила

| Область | Источник истины | Что важно при изменении |
|---|---|---|
| Каталог | Products.Id — GUID, OzonProductId — уникальный bigint. ProductSnapshots — исходные срезы | IsTracked в Products задаёт стартовый набор. По нему нельзя определять личный список |
| Личное отслеживание | AccountProducts с ключом AccountId + ProductId. AccountSnapshots связан с этой парой | ReadAsync использует личные срезы, при полном отсутствии — исходные. CROSS APPLY не возвращает товар без обоих источников |
| Конкурентные записи | SqlProductRepository.BeginAsync получает sp_getapplock по аккаунту на транзакцию с ожиданием до 10 секунд | Не разрывать транзакцию записи среза и AlertAsync. Блокировка упорядочивает запросы, но не определяет возраст данных из формы |
| Уведомления | PriceNotifications сохраняет цену и цель на момент события | Счётчик охватывает все непрочитанные, список ограничен сотней. История уведомлений сохраняется при снятии товара |
| Учётная запись | Accounts — вход, AccountProfiles — контактные поля, фото, настройки и тариф | Отвязка контакта не меняет логин. UserProfiles и ChatMessages — источник прежних демоданных для первого аккаунта |
| Чат и экспорт | AccountChatMessages и Subscription в AccountProfiles | Pro для чата, Plus/Pro для CSV. ChatAsync повторно проверяет тариф под блокировкой. Отмена этой проверки меняет поведение при параллельной смене тарифа |
| Аналитика | SQL хранит состояния, chartData.ts вычисляет изменения, AnalyticsChart.tsx строит шкалу | Для сравнения нужны предыдущее окно и базовый срез. Минимум цены по всем наблюдениям может отличаться от минимума дневных закрытий |

На чистой базе setup.sql задаёт 12 × 30 + 6 × 61 = 726 исходных срезов. Для нового аккаунта при стандартных флагах копируется 6 × 30 + 6 × 61 = 546 срезов. Это расчёт по скрипту, не замер конкретной базы.

**Область влияния.** Локально можно менять подписи, стили конкретной страницы и внутренние вычисления чистых функций при сохранении их тестов. Изменение Product.History затрагивает карточку, сравнение, статистику, журнал, демочат, API и тесты. Изменение имени cookie, claim или apiBase затрагивает все личные операции. Схему проверять вместе с setup.sql, дополнительными скриптами, репозиториями и путями обновления старой БД.

## 6. Технологический стек

| Технология | Где используется | Для чего нужна |
|---|---|---|
| C#, .NET 10, ASP.NET Core Web SDK | csproj, Program.cs | net10.0, MVC, DI, cookie, Data Protection, ограничение частоты. Версия языка отдельно не закреплена |
| Microsoft.Data.SqlClient 6.1.7 | Services/Sql* | ADO.NET, SqlConnection, SqlCommand, SqlDataReader, транзакции. EF Core отсутствует |
| System.Security.Cryptography.Pkcs 10.0.13 | csproj | Прямая ссылка NuGet. Явное обращение к API пакета в прикладном коде не найдено, необходимость проверить отдельно |
| SQL Server 2022 Developer | compose.yaml, Database | Образ 2022-latest, T-SQL, sqlcmd из mssql-tools18. Локально README указывает SQL Server 2019+ |
| React и React DOM 19.2.8, lucide-react 1.28.0 | ClientApp/src | Компоненты, состояние, эффекты, значки. Графики рисуются SVG |
| TypeScript 6.0.3, Vite 8.2.0, @vitejs/plugin-react 6.0.5 | ClientApp | Проверка типов, dev-сервер и сборка |
| Oxlint 1.76.0, @types/node 24.13.3, @types/react 19.2.18, @types/react-dom 19.2.4 | ClientApp | Линтер и типы. npm-версии взяты из package-lock.json |
| Node 24, .NET SDK и runtime 10.0 | Dockerfile | Многоэтапная сборка. Конкретный патч образов не зафиксирован |
| Docker Compose, cmd, PowerShell, Bash | compose.yaml, Start.cmd, Stop.cmd, Database | Локальный запуск и подготовка БД. Версии инструментов не закреплены |
| node:test, node:assert/strict, PowerShell | scripts | Проверки расчётов и сценариев через HTTP |

## 7. Технический аудит

**Что сохранять при рефакторинге.** Уникальный NormalizedEmail и отдельный AccountInfo, параметры SqlCommand для значений, фильтрацию по AccountId, сохранение истории после снятия товара, порядок CapturedAt + Id и транзакцию срабатывания цели. В SqlProfileRepository.UpdateColumnsAsync имена полей выбираются внутренними константами. Переносить выбор колонок в клиентскую форму не требуется.


Статический анализ снимка. Указаны наблюдаемые свойства кода и отдельно их возможные последствия. Приоритет зависит от среды. Задержка API и нагрузка SQL не измерялись. Оснований объявлять текущую скорость критической нет. Это обзор реализации и поведения с данными, без проверки защищённости развёрнутого сервиса.

### Критические при указанных условиях

| ID и место | Факт и последствия | Предлагаемое изменение и затронутые файлы | Проверка |
|---|---|---|---|
| К1 · [SqlAccountRepository.cs, 28–46](Services/SqlAccountRepository.cs#L28) | Первая регистрация наследует поля прежнего UserProfiles, фото, тариф и ChatMessages. README описывает это поведение. При обновлении непустой БД личные сведения могут достаться случайному первому аккаунту, включая тестовый. Для чистого локального демо с пустым профилем последствия иные | Перед переносом общей базы сделать копию. Согласовать получателя и вынести перенос в явный одноразовый шаг владельца. В RegisterAsync оставить создание нового профиля. Проверить Database/accounts.sql, setup.sql, README и оба smoke-теста. Не стирать старые записи | На отдельной копии с контрольным профилем и чатом создать A и B. Без переноса ни один их не получает. После явного переноса данные только у выбранного владельца. Повтор не дублирует чат |
| К2 · [setup.sql, 158–232](Database/setup.sql#L158), [accounts.sql, 55–129](Database/accounts.sql#L55) | Создание нескольких таблиц проверяется одним условием отсутствия Accounts. В неполной старой схеме наличие Accounts не гарантирует AccountSnapshots, AccountProfiles или PriceNotifications. Последующие ALTER или рабочие запросы могут завершиться ошибкой. Штатный запуск с нуля этим не опровергается | До обновления старых баз добавить проверку обязательных объектов по зависимостям. В обоих SQL-файлах разделить шаги создания, явно останавливать несовместимую схему. Согласовать контроль после установки в docker-init.sh | Прогнать на пустой БД, на копии старой и на неполной схеме. Проверить повторный прогон, сохранение существующих Id и истории, отсутствие частичного продолжения при ошибке |

### Важные для текущей реализации

| ID и место | Проблема и влияние | Исправление и затронутые файлы | Проверка |
|---|---|---|---|
| В1 · [Program.cs, 69–81](Program.cs#L69), [Start.cmd, 26–33](Start.cmd#L26) | Любая SqlException описана как недоступность БД. Проверка главной страницы подтверждает только выдачу HTML. Даже при успешном init позже возможна ошибка запроса. Для клиента сбой входа, неверная схема и ошибка операции выглядят одинаково | В Program.cs классифицировать известные ситуации, писать операцию и идентификатор запроса в журнал, оставлять нейтральное сообщение и поле message. Сохранить остановку init при ошибке. Уточнить подсказки Start.cmd и README. Не считать анонимный 401 доказательством чтения БД | На тестовой установке проверить успешный вход и запрос товаров, остановленную БД и контролируемую ошибку операции. Сопоставить сообщение и журнал, исключить вывод строки подключения |
| В2 · [SqlProductRepository.cs, 16–79](Services/SqlProductRepository.cs#L16) | Один запрос списка возвращает строку на каждый срез с повтором полей товара. Затем создаются объекты, разворачиваются списки и сериализуется полная история. Это рост объёма строк, не N+1. Повторяется в каталоге и экспорте | В том же репозитории сначала выделить проекцию последнего среза для ExportController. Потом добавить компактное чтение в IProductRepository и явный DTO в Contracts для списка. Сохранить личный приоритет, сортировку и полную старую выдачу. DemoAssistant нужны как минимум две точки для падения цены | Сопоставить поля и порядок, случай с одинаковым временем, пустой каталог, два аккаунта. Измерить строки SQL, размер JSON и медиану времени на одинаковых БД с 30 и 365 срезами |
| В3 · [ProductsController.cs, 23–49](Controllers/ProductsController.cs#L23), SqlProductRepository.cs, 95–159 | После commit добавления и настроек отдельно вызывается GetByOzonIdAsync. Возможна промежуточная запись другого запроса и пустой или несогласованный ответ. Плата за второе чтение включает историю | В IProductRepository и реализации позволить операции вернуть сохранённый результат из той же транзакции. Не удерживать транзакцию во время HTTP. В контроллере сохранить статусы, Location и форму ответа | Параллельные add/delete и preferences/delete для тестового товара, два одновременных добавления. Проверить 201 с телом, конфликт 409, отсутствие ложного успеха с пустым телом |
| В4 · [TrackingPages.tsx, 22–36](ClientApp/src/TrackingPages.tsx#L22), [App.tsx, 1666–1671](ClientApp/src/App.tsx#L1666) | Избранное и цель отправляются вместе. Устаревший объект из другой вкладки может вернуть старую цель. В ProductTools текст цели инициализируется один раз на товар. SQL-блокировка не обновляет данные формы | Сначала синхронизировать нетронутую форму с новой моделью. В trackingApi.ts, AccountRequests.cs, ProductsController и SqlProductRepository согласовать направленное изменение одного поля с сохранением старого PUT. Отличать отсутствие поля от явного null для сброса | Две вкладки. Изменить цель в A, переключить сердце в B. Проверить обе записи, отдельно очистку цели, отсутствие повторного уведомления и сохранность незавершённого ввода |
| В5 · [App.tsx, 1490–1594](ClientApp/src/App.tsx#L1490), [DemoData.tsx, 28–39](ClientApp/src/DemoData.tsx#L28) | loadInbox вызывается собственным эффектом и после loadProducts. Любая замена products запрашивает каталог заново, даже при смене избранного. Устаревший ответ loadProducts может затереть новое состояние. Выбранный объект остаётся при отсутствии в новом списке | В App.tsx назначить одного владельца начальной загрузки, отменять устаревшие чтения через signal из productsApi.ts, проверять поколение ответа после записи. В DemoData.tsx обновлять каталог по изменившимся данным, учитывать и изменения цен. Хранить выбранный id | Сеть браузера в собранной версии: один начальный запрос входящих, смена сердца не перечитывает каталог. Задержать GET, завершить удаление раньше, проверить отсутствие возврата карточки |
| В6 · [SqlProductRepository.cs, 131–181](Services/SqlProductRepository.cs#L131) | AlertAsync дважды выбирает последние цены всех активных целей аккаунта даже при изменении одного товара. Изменение A может переоценить B после включения уведомлений. Семантика глобального пересчёта требует решения | Сначала закрепить ожидаемое правило в account-workflow.test.mjs. В AlertAsync один раз подготовить набор цен для INSERT и UPDATE в общей транзакции. Сужать набор только после решения о поведении B | Цены ниже, равны и выше цели, повтор ниже, отключение и включение, два SKU и два аккаунта. Сравнить планы и логические чтения. Уже есть IX_AccountSnapshots_Time |
| В7 · [SqlProfileRepository.cs, 12–119](Services/SqlProfileRepository.cs#L12), ChatController.cs, 20–27 | Анкета, бинарные данные и транзакция чата в одном классе. Send читает весь профиль и полную историю товаров, затем ChatAsync ещё раз проверяет тариф. Последняя проверка защищает согласованность операции | Отделить SQL чата от анкеты. Для предварительного решения получать только тариф, сохранить окончательную проверку в транзакции. В ChatController оставить HTTP и передать подготовку ответа в небольшой сервис, использующий DemoAssistant. Обновить DI в Program.cs | Basic/Plus получают 403. Pro получает пару сообщений. Смена тарифа не удаляет историю. Проверить изоляцию и последние 100 сообщений |
| В8 · [App.tsx, 1918–1935](ClientApp/src/App.tsx#L1918), authApi.ts, productsApi.ts, client.ts | Любая ошибка me превращается в отсутствие сессии. Обёртки по-разному разбирают message и errors. При обрыве связи появляется форма входа | В client.ts выделить общий разбор статуса и ошибки, подключить в authApi и productsApi. В App различать 401 и временный сбой. Не отправлять глобальный session-expired на предсказуемый отказ login | Раздельно воспроизвести 401, 400 с errors, 429, 503 и отсутствие сети. Проверить logout 204, CSV и multipart |
| В9 · [SqlAccountRepository.cs, 39–43](Services/SqlAccountRepository.cs#L39), [setup.sql, 254–286](Database/setup.sql#L254) | Регистрация копирует исходные точки внутри Serializable. Добавление новых SKU тиражирует историю по аккаунтам. Это цена изолированных демосценариев, а не случайные дубликаты | Измерить длительность регистрации и рост обеих таблиц. Сначала отделить создание стартового набора в метод репозитория и согласовать его с setup.sql. Не заменять копирование общей динамической историей без решения о неизменности исходных точек | На копии демобазы сравнить до и после количество личных точек, повторное добавление и сценарий A при неизменном B. Проверить регистрацию двух пользователей |
| В10 · [App.tsx, 534–1917](ClientApp/src/App.tsx#L534) | Страницы, запросы, таймеры, темы и навигация меняются в одном файле. Перенос всего Dashboard сразу усложнит поиск регрессий | По одной извлекать страницы с явными props, затем эффекты товаров и входящих в отдельные хуки. Обновлять импорты App.tsx и стили App.css только по месту. Не вводить глобальное хранилище ради размера файла | После каждого переноса сборка, переключение страниц и аккаунтов, тема, сравнение 2–3 товаров, закрытие диалога и очистка таймеров |

### Проверяемый пример из бизнес-логики

**В11 · [SqlProductRepository.SimulateAsync, 167–175](Services/SqlProductRepository.cs#L167)**. Для random и sale при остатке меньше пяти прибавляется 50 единиц, а счётчик продаж растёт на три. При нулевом остатке получается 50 на складе и три новых продажи. Если правило означает поступление 50 и продажу трёх, итог должен быть 47. Если 50 — чистое изменение, расчёт допустим. Интерпретация не определена, поэтому это вопрос о модели, а не доказанная ошибка.

Перед изменениями зафиксировать правило в README.md и scripts/account-workflow.test.mjs. При выборе первого варианта изменить только расчёт остатков в SimulateAsync. Проверить последовательность outOfStock → sale, границу 4/5, явный restock без увеличения продаж и неизменность другого аккаунта. Этот пример удобно разобрать при работе с В6.

### Желательные улучшения

| ID и место | Наблюдение и причина | Предложение и файлы | Проверка |
|---|---|---|---|
| Ж1 · Contracts/AccountRequests.cs:16–33, Models/Account.cs:5–7 | По имени файла трудно найти DTO товара, сценария и входящих | При очередной правке сгруппировать типы по предмету, сохранить namespace и JSON. Обновить ссылки в документации | Сборка, сравнение JSON и старых HTTP-примеров |
| Ж2 · ExportController.cs:13–30, ProfileController.cs:43–56 | Формат CSV и определение типа картинки неудобно проверять отдельно | Извлечь чистые функции форматирования и проверки файла, не создавать для них SQL-репозитории | Кавычки, разделитель, русские цены, PNG/JPEG/WebP, пустой и слишком большой файл |
| Ж3 · SqlNotificationRepository.cs:9–27 | ReadAll обновляет и прочитанные строки. Число непрочитанных может превышать размер страницы | Ограничить массовую запись непрочитанными. Сохранить результат повторного одиночного read и пояснить счётчик в TrackingPages.tsx | 101 событие, повторная отметка, неизменность первого ReadAt, чужой аккаунт без изменений |
| Ж4 · scripts/account-workflow.test.mjs и ClientApp/README.md | Большой интеграционный сценарий скрывает место отказа, шаблонная памятка Vite не описывает реальные связи | Разбить проверки на именованные этапы с отдельными данными, связать клиентский README с этим документом и корневым запуском | Каждый сценарий исполним отдельно на тестовой БД, старые проверки сохранены |

## 8. Предлагаемые границы API

**Ниже — эскиз, не реализованные классы и маршруты.** Оставить один csproj и существующие URL. Сначала разделять решения и операции ввода-вывода внутри приложения. Интерфейс вводить в месте, где действительно нужно заменить зависимость в тесте или поддерживать две реализации.

| Текущая область | Оставить в контроллере | Куда вынести и почему |
|---|---|---|
| Products и Catalog | Разбор HTTP, 201 и Location, 404/409. Catalog остаётся самостоятельным ресурсом доступных товаров | Чтение списка и деталей развести внутри SqlProductRepository. При усложнении отслеживания выделить прикладной обработчик, который принимает артикул и команду. Целостность SQL-записи остаётся в репозитории |
| Preferences, Demo и Notifications | У товара остаётся preferences, у уведомлений — чтение. Оба демомаршрута сохраняются | Единый обработчик демокоманды с проверкой Demo:Enabled. Оставить атомарную запись среза и события. Не отделять избранное в контроллер ради одного флага |
| Profile и Auth | Различать логин и контактную почту. Cookie и ответы остаются в HTTP-слое | Регистрацию отделить от переноса. При росте операций с файлами выделить обработчик аватара. Разделить файлы DTO по назначению, не менять JSON |
| Chat и Export | Коды доступа, отправка файла и сообщений | Чат получает собственные методы хранения и координации. CSV использует компактные строки, форматирование проверяется без обращения к БД |
| Статистика и история | Сначала сохранить текущий GET по артикулу вместе с history | Отдельный ProductAnalyticsController пока не нужен. Если загрузку диапазона подтвердят замеры, добавить узкое чтение истории в ProductsController. Отдельный контроллер оправдан при нескольких самостоятельных операциях |

### Как уменьшить ответы, сохранив совместимость

1. Зафиксировать примеры текущего JSON. Ввести отдельное представление ответа товара с прежними именами, null, типами и порядком срезов. Не отдавать Account вместо AccountInfo.
2. Начать с CSV, где история не выводится. Затем можно договориться об опциональном параметре `includeHistory=false` у списка и каталога. **Сейчас такого режима нет.** Без параметра старые клиенты продолжают получать полный Product. На клиенте у краткой строки должен быть собственный тип, чтобы отсутствие загрузки нельзя было принять за пустую историю.
3. Подключить уже имеющийся GET по артикулу к карточке и статистике. Сравнение загружает историю выбранных товаров. Общая лента на первом шаге может получать прежний полный список только при открытии. Не отправлять отдельный запрос за каждым товаром на главной.
4. Сбрасывать кэш деталей при смене аккаунта, снятии товара и изменении срезов. До переноса всех потребителей сохранить старый загрузчик. Для отката достаточно вернуть клиент на старый режим.
5. Если потребуется ограничивать период на сервере, согласовать границы в часовом поясе браузера, предыдущий период и одну точку до него. Проверить совпадение продаж за первый день и недель на границе года.

<a id="roadmap"></a>
## 9. Последовательность работ

Каждая строка — самостоятельный кандидат на коммит. Сложность относительная. Низкая — локальное изменение, средняя — несколько зависимостей, высокая — данные или контракт между слоями. Проверки писать перед изменением соответствующего поведения. Последний шаг объединяет уже накопленные тесты.

| № | Что сделать | Файлы | Ожидаемый результат | Сложность | Критерий готовности |
|---|---|---|---|---|---|
| 1 | Зафиксировать нынешние ответы и диагностику В1 | Program.cs, README.md, Start.cmd, scripts/Smoke-Test.ps1 | Сбой старта отличим от ошибки операции | Средняя | Статика, init и чтение БД проверены раздельно, сохранён message, тесты 401 и входа проходят |
| 2 | Согласовать и изолировать наследование К1 до работы с непустой БД | SqlAccountRepository.cs, Database/accounts.sql, README.md, account-workflow.test.mjs | Понятный владелец прежних данных | Высокая | Проверены новая база, перенос и повтор без потери профиля |
| 3 | Контроль схемы К2 | setup.sql, accounts.sql, docker-init.sh | Повторяемая подготовка | Высокая | Два успешных запуска с одинаковыми данными и понятная остановка на несовместимой копии |
| 4 | Развести чтение и запись товаров, зафиксировать поведение В3 | IProductRepository.cs, SqlProductRepository.cs, ProductsController.cs | Стабильный результат команды | Средняя | Проверены 201, 404, 409 и параллельные операции |
| 5 | Выделить компактное чтение для CSV, проверить Ж2 | SqlProductRepository.cs, IProductRepository.cs, ExportController.cs | Экспорт без материализации истории | Средняя | Тот же CSV и доступ по тарифу, одна строка SQL на товар |
| 6 | Выделить типы ответов и согласовать предпочтения В4 | Contracts, ProductsController.cs, SqlProductRepository.cs, trackingApi.ts, TrackingPages.tsx | Сохранение независимых настроек без потери цели | Высокая | Старый PUT и две вкладки проверены, старые клиенты читают ответ |
| 7 | Разделить чат и профиль В7 | SqlProfileRepository.cs, ChatController.cs, DemoAssistant.cs, Program.cs | Отдельно проверяемое решение о сообщениях и доступе | Средняя | Тесты Basic, Plus, Pro и изоляции проходят |
| 8 | Уточнить В11, затем оптимизировать цели и отметки В6, Ж3 по отдельности | SqlProductRepository.cs, SqlNotificationRepository.cs, account-workflow.test.mjs | Меньше повторных чтений и записей | Средняя | Согласована область пересчёта, проверены повторные события, сравнены планы |
| 9 | Проверить стоимость роста В9 и компактный список В2 | setup.sql, SqlAccountRepository.cs, SqlProductRepository.cs, ProductsController.cs, CatalogController.cs | Контролируемый размер выборки | Высокая | Сравнены измерения на двух объёмах данных. Прежняя выдача без параметра не изменилась |
| 10 | Исправить ошибки и дубли запросов В5, В8 | App.tsx, DemoData.tsx, api/client.ts, authApi.ts, productsApi.ts | Одна согласованная загрузка | Средняя | Проверены задержки, отмена, 401/503, отсутствие повторных запросов |
| 11 | Перевести страницы на раздельное чтение | Product.ts, productsApi.ts, App.tsx, TrackingPages.tsx, AnalyticsChart.tsx | Список легче, аналитика прежняя | Высокая | Совпали список, карточка, журнал, сравнение и границы графиков без запроса на каждую строку |
| 12 | Выделять по одной странице и группе DTO В10, Ж1 | App.tsx, App.css, Contracts, Models | У каждого файла понятная задача | Средняя | Отдельные небольшие коммиты, неизменные URL и интерфейс, build и lint |
| 13 | Упростить повторные проверки Ж4 | scripts/*, ClientApp/README.md, README.md | Воспроизводимая проверка после каждого шага | Средняя | Каждая проверка сообщает, какой сценарий упал. Сохранились проверки двух аккаунтов |

### Что проверено и как повторить

Сверены дерево Git, 85 текстовых файлов, атрибуты восьми контроллеров, клиентские вызовы, SQL и сценарии. В изолированной копии на Node 24.24.0 прошли 12 тестов chart-data. Не запускались SQL Server, Docker Compose, сборка .NET и клиента, HTTP-сценарии, PowerShell и визуальная проверка. В среде аудита нет Docker и dotnet. Итоги по SQL и сетевым запросам — выводы из исходников.

Базовые команды из корня проекта для будущей проверки:

```powershell
dotnet build OzonTracker.Api.csproj
node --test scripts/chart-data.test.mjs
Push-Location ClientApp
npm ci
npm run build
npm run lint
Pop-Location
```

Следующий блок изменяет данные. Использовать только отдельную тестовую базу с подготовленной схемой и работающим сервером. Тестовые аккаунты остаются в ней. Учесть К1 до первой регистрации. Для локального API без Docker заменить порт на 5080.

```powershell
$env:TRACKER_TEST_URL = "http://localhost:5180"
node --test scripts/account-workflow.test.mjs
.\scripts\Smoke-Test.ps1 -BaseUrl $env:TRACKER_TEST_URL -AllowDemoChanges
.\scripts\Profile-Smoke-Test.ps1 -BaseUrl $env:TRACKER_TEST_URL -AllowDemoChanges
```

**Точка остановки.** Документ не меняет поведение приложения. Первый небольшой шаг после согласования — воспроизвести запуск на тестовой БД и зафиксировать диагностику В1. Если предстоит обновление старой базы с личными данными, сначала решить К1 и К2 на её копии.
