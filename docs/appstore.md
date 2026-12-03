# App Store: тексты и настройки

## Основное
- Название: **Hearthmend: Merge Village** (с 1.2.1 на каждом языке свое: «Hearthmend: Деревня слияний» и т.д.)
- Подзаголовок (30 символов): Cozy town builder puzzle
- Все тексты страницы по языкам: `docs/listing/listing.json` (источник правды для `tools/asc_listing.py`).
  Ключевые слова не повторяют слов из названия и подзаголовка: App Store ищет по ним вместе, повтор тратит место
- Категория: Games → Puzzle, дополнительная Games → Casual
- Возраст: 4+
- Privacy (с 1.2): Identifiers → Device ID; Location → Coarse Location; Purchases → Purchase History; Usage Data → Product Interaction; Diagnostics → Other Diagnostic Data (модель, версия iOS в отзывах); User Content → Customer Support (сообщения разработчику). Везде: не связано с личностью, не для отслеживания. Цели: Analytics, для Customer Support - App Functionality. До 1.1 было Data Not Collected
- Ссылка на политику: docs/privacy.html (нужно опубликовать, см. ниже)

## Описание (en)
Bring a forgotten village back to life, one merge at a time.

Merge seeds into pumpkins, twigs into benches and pebbles into golden lanterns. Fill the villagers' orders, earn stars and rebuild the square, the farmstead and the riverside, building by building, in charming pixel art.

• Relaxing merge-2 puzzle with no timers that punish you
• Rebuild a whole village: well, inn, market, windmill, smithy and more
• New neighbours move in and bring new merge chains
• Firefly jar: energy never goes to waste while you're away
• Weekend festivals with a story choice: whose wish will you grant?
• Decorate the village your way: place event decorations anywhere
• Daily gifts, levels and cozy music

## Описание (ru)
Верни к жизни забытую деревню, слияние за слиянием.

Сливай семена в тыквы, веточки в скамейки, камешки в золотые фонари. Выполняй заказы жителей, получай звёзды и отстраивай площадь, хутор и берег реки, дом за домом, в уютном пиксель-арте.

• Спокойная головоломка на слияние без наказаний таймерами
• Целая деревня: колодец, трактир, рынок, мельница, кузня и другое
• Новые жители приезжают и приносят новые цепочки
• Кувшин светлячков: энергия не сгорает, пока тебя нет
• Праздники по выходным с выбором: чью мечту исполнишь ты?
• Укрась деревню по-своему: ставь украшения куда хочешь
• Подарки каждый день, уровни и уютная музыка

## Ключевые слова (100 символов)
en: farm,garden,decorate,pixel,relax,offline,story,home,makeover,quest,fantasy,renovate,craft,island
ru: соединять,объединять,пиксель,головоломка,сад,огород,дом,ремонт,дизайн,спокойная,оффлайн,история
Остальные языки: `docs/listing/listing.json`.

## Иконка
Основная - деревня на островке (`tools/make_icon.py`), альтернативная `AppIconAlt` - тыква на лучах (`--alt`).
Обе в сборке: в App Store Connect -> Product Page Optimization можно поставить тест иконок.

## In-App Events и фичеринг
События: `docs/listing/events.json`, картинки `tools/event_media.py`, загрузка `tools/asc_events.py`, заявка на фичеринг
`tools/asc_nomination.py`. Запуск: workflow In-App Events (флажок submit кладет события в заявку на проверку вместе с версией).
Даты событий считать по расписанию игры (праздники пт-вс, большие события пн-чт), обновлять раз в месяц.

## Promotional text
en: This weekend: Fair by the Well! Help Mila or Tim and win a unique decoration.
ru: В эти выходные: ярмарка у колодца! Помоги Миле или Тиму и получи уникальное украшение.

## Что нужно от Игоря перед отправкой
1. Опубликовать docs/privacy.html по постоянному адресу (например, публичный репозиторий hearthmend-legal с GitHub Pages) и вписать адрес в Links.privacy.
2. App Store Connect: принять Paid Apps, создать приложение и покупки из docs/monetization.md.
3. Ключ App Store Connect API (Issuer ID, Key ID, .p8) в секреты репозитория для загрузки в TestFlight из CI.
