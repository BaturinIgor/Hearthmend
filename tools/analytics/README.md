# Статистика Hearthmend (Google Analytics for Firebase)

С версии 1.2, схема как в ZenHab. Обертка: `Hearthmend/App/Analytics.swift`. Продукт `FirebaseAnalyticsCore`
(без IDFA/AdSupport), IDFV и рекламные сигналы выключены в `project.yml`. Личного не уходит: только счетчики
и id игровых данных (задачи, районы, цепочки, товары).

## Что уходит

| Событие | Когда |
|---|---|
| `app_installed` (`is_update`) | первый запуск версии со статистикой; `is_update = 1` у обновившихся с 1.1 |
| `tutorial_step` (`step`, `step_name`) | игрок дошел до шага обучения: 1 merge (генератор нажат), 2 deliver, 3 build, 4 done |
| `tutorial_complete` | обучение пройдено до конца |
| `tutorial_skipped` (`step`) | обучение пропущено кнопкой (тогда `tutorial_step` за пропущенные шаги не уходят) |
| `level_up` (`level`) | новый уровень |
| `task_built` (`task`, `district`, `tasks_done`, `level`) | построена задача деревни |
| `district_done` (`district`, `district_index`, `level`) | отстроен весь район |
| `chain_unlocked` (`chain`, `level`) | открыта новая цепочка |
| `shortage_shown` (`kind`: energy / gems / coins, `need`) | всплыло окно «не хватает» |
| `purchase_started` / `purchase_cancelled` / `purchase_failed` (`purchase_product_id`) | покупка за деньги |
| `purchase` (`value`, `currency`, `item_id`) | покупка прошла: стандартное событие GA4, доход в отчетах |
| `screen_view` (`screen_name`: Board, Village, Shop, ShopFromShortage, Settings, Feedback) | показ экрана |
| `review_prompt_shown` (`level`, `days_played`) | показан системный запрос оценки (`Hearthmend/App/ReviewPrompt.swift`) |
| `feedback_sent` (`kind`: bug / idea / other, `via`: telegram / mail) | отправлено сообщение разработчику |
| `item_mended` (`chain`, `tier`) | починена сломанная вещь (механики поля 1.2, `Sources/HearthCore/BoardLife.swift`) |
| `hearth_fueled` (`tier`) | в очаг брошен предмет леса |
| `mechanic_seen` (`mechanic`: life / hearth / broken) | игрок впервые встретил механику поля |
| `daily_state` | раз в день: уровень, звезды, монеты, кристаллы, энергия, район, всего заказов и слияний, стрик, покупки |
| user properties `build_type`, `first_seen_week`, `level`, `is_vip`, `is_payer` | для разрезов и когорт |

С 1.2.1 - где игроки теряются:

| Событие | Когда |
|---|---|
| `session_begin` (`level`, `tutorial_step`, `energy`, `hours_away`) | приложение стало активным; `hours_away` - сколько часов не заходил |
| `session_end` (`duration_sec`, `level`, `tutorial_step`, `energy`, `gems`, `stars`, `free_cells`, `deliverable_orders`, `can_build`, `merges`, `orders`, `levels_gained`, `built`, `district`, `last_blocker`, `blocker_age_sec`, `n_*`) | ушел в фон: с чем ушел и обо что споткнулся последним. `n_spawn`, `n_merge`, `n_move`, `n_basket_in`, `n_adv_*`, `n_village_edit`, `n_debris_tap` - сколько раз за сессию |
| `blocked` (`kind`: board_full / no_stars / basket_full / adventure_no_moves / adventure_no_room, плюс `source`, `event`, `action`) | игрок уперся; не чаще раза в минуту на вид. Нехватка энергии, монет и кристаллов - по-прежнему `shortage_shown` |
| `first_spawn`, `first_merge`, `first_order`, `first_build`, `first_level_2/3/5/10`, `first_purchase_started`, `first_adventure_<вид>` | первый раз за игру: шаги воронки новичка |
| `order_delivered` (`needs`, `max_tier`, `chains`, `coins`, `stars`, `orders_total`, `level`) | сдан заказ |
| `tier_reached` (`chain`, `tier`, `level`) | новая лучшая ступень в цепочке |
| `chest_opened` (`kind`, `coins`, `gems`), `bubble_popped`, `generator_merged`, `thicket_unlocked` | события поля |
| `item_sold` (`chain`, `tier`, `coins`), `sale_undone`, `boost_toggled` (`on`) | продажа и ускорение |
| `energy_bought` (`currency`), `coins_bought`, `basket_slot_bought`, `jar_opened` (`paid`, `energy`) | траты внутри игры |
| `daily_claimed` (`streak`), `reward_claimed` (`source`: quest / quest_chest / album / album_chain / friend / achievement / merchant / shop_gift / pet / adventure_daily) | награды |
| `event_choice` (`event`, `choice`), `event_milestone` (`event`, `claimed`, `tokens`), `barter_trade` (`finished`) | праздники выходного дня и обмен |
| `pet_adopted` (`pet`), `decor_placed`, `story_seen` (`story`), `journal_tab` (`tab`), `setting_changed` (`setting`, `on`), `shortage_to_shop` (`kind`) | остальное |
| `screen_view` | добавлены Event, Adventure, AdventureTrack, Pets, Journal, Barter, Postcard, Basket, Jar, Daily, Story |

У всех событий есть параметры `screen` (экран, на котором случилось), `session_number` и `sec_since_install`
(секунд от первого запуска: время до шага воронки).

## Включение (владелец)

1. Firebase console → проект с остальными приложениями → «Добавить приложение» → iOS,
   bundle ID `com.personal.hearthmend`, имя Hearthmend. Скачать `GoogleService-Info.plist`.
2. Секрет GitHub: `gh secret set GOOGLE_SERVICE_INFO_PLIST < ~/Downloads/GoogleService-Info.plist`.
   Для локальной проверки положить файл в `tools/analytics/` (он в .gitignore).
3. Сборка TestFlight кладет plist сама (`tools/analytics/add_firebase_config.sh com.personal.hearthmend`).
   Без секрета или с plist на другой bundle ID сборка не падает: warning в логе, статистика выключена.
4. GA4 → Администратор → «Специальные определения»: user property `build_type` (и `level`, `is_payer`),
   параметры событий `step`, `step_name`, `task`, `district`, `kind`, `purchase_product_id`. Без этого их не видно в отчетах.
   С 1.2.1 еще (scope Event): `last_blocker`, `duration_sec` (метрика), `sec_since_install` (метрика), `session_number`,
   `tutorial_step`, `free_cells` (метрика), `deliverable_orders` (метрика), `source`, `chain`, `tier`, `event`, `choice`, `screen`.
   Отправляют только сборки из App Store: TestFlight, Debug и симулятор молчат (кроме запуска с `-AnalyticsDebug`).
   `build_type` остается на случай таких отладочных запусков.
5. App Store Connect → App Privacy: см. `docs/appstore.md` (раздел «Основное»). Политика: `docs/privacy.html`,
   скопировать в репозиторий hearthmend-legal вместе с выходом 1.2.

Локально: plist в `Hearthmend/Resources/`, `xcodegen generate`, запуск с `-AnalyticsDebug -FIRDebugEnabled`,
события видны в Firebase → DebugView. В Debug, на симуляторе и в демо (`-demo`, `-shot`) без этих аргументов ничего не уходит.

## Отзывы

Кнопка «Написать разработчику» в настройках (`Hearthmend/UI/FeedbackView.swift`). Сообщение уходит в Telegram-бот,
если заданы секреты `FEEDBACK_BOT_TOKEN` и `FEEDBACK_CHAT_ID` (подходит тот же бот, что у ZenHab), иначе
открывается письмо на `dawnwell.app+hearthmend@gmail.com`. К тексту добавляются версия игры и iOS, модель устройства и уровень.

## Воронка первой сессии

GA4 → «Исследования» → «Анализ последовательностей»: `first_open` → `tutorial_step` (step 1) → step 2 → step 3
→ `tutorial_complete` → `task_built` → `level_up` (level 3), фильтр `build_type = appstore`.
Удержание: «Когорты» по `first_seen_week`. Где игрок упирается: `shortage_shown` по `kind` и `level`.

Воронка новичка по времени: `first_open` → `first_spawn` → `first_merge` → `first_order` → `first_build` → `first_level_3`,
медиана `sec_since_install` на каждом шаге. Где бросают: `session_end` с `session_number = 1`, разбивка по `last_blocker`,
`tutorial_step` и `screen`; если `deliverable_orders > 0` или `can_build = 1`, игрок ушел, не поняв, что делать дальше.
