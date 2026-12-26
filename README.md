# Yandex Speedtest — плагин для Noctalia

[Русский](#yandex-speedtest--плагин-для-noctalia) · [English](#yandex-speedtest--noctalia-plugin)

Тест скорости интернета прямо в панели Noctalia на базе
[internetometer CLI](https://github.com/Master290/internetometer-cli).
Работает в России без VPN — без Ookla.

## Возможности

- Скорость загрузки, отдачи и пинг измеряются через Яндекс Интернетометр
- Кольцевая шкала с делениями (шаг настраивается) и плитки загрузки, отдачи
  и пинга в цветах системной палитры
- Сведения о подключении (провайдер, регион, IPv4) и время последнего теста
- Хранится только последний результат, он сохраняется между перезапусками
- Интерфейс на русском и английском (по языку системы)
- Цвет анимации теста (крутящийся значок в баре и кнопка обновления в панели)
  настраивается: роль системной палитры или свой HEX-цвет
- При запуске оболочки тест не запускается сам. Последний результат
  восстанавливается из сохранённой записи, а тест вы запускаете вручную
  (открытие панели, когда результата ещё нет, тоже запускает тест). Если панель
  закрыта, результат приходит уведомлением (и виден в подсказке виджета), а при
  открытой панели появляется прямо в ней без уведомления

## Требования

### 1. internetometer CLI

Плагин вызывает `internetometer -all -json`. Установите CLI из
[Master290/internetometer-cli](https://github.com/Master290/internetometer-cli).
В Arch Linux он есть в AUR:

```sh
yay -S internetometer-cli
```

Если бинарника нет в `PATH` или вы хотите использовать скрипт-обёртку, укажите
путь к нему в настройке `command` — см. [Конфигурация](#конфигурация).

### 2. Noctalia

- Noctalia v5 с plugin API 55+ (разрабатывалось на v5.8.0)

## Установка плагина

Источник плагинов — это каталог, внутри которого *лежат* папки плагинов, а имя
папки должно совпадать с частью id плагина после `/` (`yandex-speedtest`).

```sh
# 1. Клонируйте репозиторий в каталог-источник плагинов
git clone https://github.com/1R0N3k/noctalia-yandex-speedtest ~/noctalia-plugins/yandex-speedtest

# 2. Зарегистрируйте родительский каталог как источник и включите плагин
noctalia msg plugins source add yandex-speedtest path ~/noctalia-plugins
noctalia msg plugins enable 1R0N3k/yandex-speedtest
```

Затем добавьте виджет в бар — через Settings → Bar → *Add Widget*
(выберите «Yandex Speedtest») или в `config.toml`:

```toml
[widget.speedtest]
type = "1R0N3k/yandex-speedtest:widget"
```

добавьте `"speedtest"` в список `end` (или `start`) вашего бара и выполните:

```sh
noctalia msg config-reload
```

## Использование

- **Левый клик** по виджету — панель с подробностями (шкала, плитки, сведения
  о подключении)
- **Правый клик** по виджету — запустить новый тест. Сам виджет показывает
  только значок, который крутится во время теста: при закрытой панели результат
  виден в уведомлении или подсказке, при открытой — в панели
- Во время теста значок в баре и кнопка обновления в панели крутятся в
  настроенном цвете анимации (по умолчанию `primary` из палитры)
- Подсказка виджета показывает загрузку, отдачу, пинг, провайдера и время
  последнего теста (или ошибку последнего неудачного теста)
- Из терминала или по горячей клавише:
  `noctalia msg plugin 1R0N3k/yandex-speedtest:service all refresh`

## Конфигурация

Откройте **Settings → Plugins → Yandex Speedtest** (шестерёнка в строке
плагина). Параметр `glyph` относится к виджету и задаётся в настройках самого
виджета на панели.

| Настройка              | Тип    | По умолчанию     | За что отвечает |
| ---------------------- | ------ | ---------------- | --------------- |
| `command`              | string | `internetometer` | Бинарник для запуска теста. Должен поддерживать `-all -json -lang -timeout`. |
| `timeout_sec`          | int    | `30`             | Сколько может длиться один тест (10–300 секунд). Ниже 30 замер может обрезаться. |
| `gauge_max`            | int    | `500`            | Скорость загрузки, при которой кольцо заполнено целиком (50–5000 Мбит/с). |
| `tick_step`            | int    | `100`            | Шаг делений и подписей шкалы (5–1000 Мбит/с). Накладывающиеся подписи пропускаются, поэтому шкала читается, даже если максимум не делится на шаг нацело. |
| `running_color`        | select | `primary`        | Цвет анимации теста (значок в баре и кнопка обновления в панели): `primary`, `secondary`, `tertiary`, `error`, цвет текста (`on_surface`) или `custom`. Роли палитры сразу следуют за системной темой. |
| `running_color_custom` | color  | `#ff8800`        | HEX-цвет при `running_color = custom` (показывается только тогда). |
| `glyph` (виджет)       | glyph  | `gauge`          | Имя значка Tabler, отображаемого в баре в состоянии покоя. |

Примечания:

- Настройки, изменённые в интерфейсе, сохраняются в
  `~/.local/state/noctalia/settings.toml` в секции
  `[plugin_settings."1R0N3k/yandex-speedtest"]` и имеют приоритет над
  значениями по умолчанию из `plugin.toml`.
- Запущенная оболочка не замечает внешних правок `settings.toml`. Чтобы
  изменить значение из терминала, используйте `noctalia msg config-set`,
  передав значение как TOML-литерал в кавычках:

  ```sh
  noctalia msg config-set 'plugin_settings."1R0N3k/yandex-speedtest".running_color' '"secondary"'
  ```

- `running_color_custom` принимает HEX-значение (`#rrggbb` / `#rrggbbaa`).
  Роли палитры, выбранные в `running_color`, берутся из активной палитры в
  момент отрисовки, поэтому цвет анимации меняется вместе с темой.

## Разработка

Правки `.luau`-файлов подхватываются автоматически; изменения манифеста
применяются после `noctalia msg config-reload`.

---

# Yandex Speedtest — Noctalia plugin

Internet speed test in your Noctalia bar, powered by the
[internetometer CLI](https://github.com/Master290/internetometer-cli).
Works in Russia without a VPN — no Ookla.

## Features

- Download / upload / ping measured via Yandex Internetometer
- Ring gauge with a tick scale (step configurable) plus stat tiles for
  download, upload and ping in the system palette colors
- Connection info (ISP, region, IPv4) and the time of the last test
- Only the last result is kept, persisted across restarts
- Russian and English UI (follows your locale)
- The test-animation color (spinning bar glyph and panel refresh button) is
  configurable: a system palette role or a custom hex color
- No test runs automatically on shell start. The last result is restored from
  the saved record, and you trigger a test yourself (opening the panel when
  there is no result yet also starts one): if the details panel is
  closed the result arrives as a notification (and in the bar tooltip), while
  with the panel open you watch it appear in the panel without a toast

## Requirements

### 1. internetometer CLI

The plugin shells out to `internetometer -all -json`. Install the CLI from
[Master290/internetometer-cli](https://github.com/Master290/internetometer-cli).
On Arch Linux it is available in the AUR:

```sh
yay -S internetometer-cli
```

If the binary is not on `PATH`, or you want to use a wrapper script instead,
point the plugin's `command` setting at it — see
[Configuration](#configuration).

### 2. Noctalia

- Noctalia v5 with plugin API 55+ (developed against v5.8.0)

## Install the plugin

A plugin source is a directory that *contains* plugin folders, and the folder
name must match the part of the plugin id after `/` (`yandex-speedtest`).

```sh
# 1. Clone this repository into a plugin source directory
git clone https://github.com/1R0N3k/noctalia-yandex-speedtest ~/noctalia-plugins/yandex-speedtest

# 2. Register the parent directory as a source and enable the plugin
noctalia msg plugins source add yandex-speedtest path ~/noctalia-plugins
noctalia msg plugins enable 1R0N3k/yandex-speedtest
```

Then add the widget to the bar — either via Settings → Bar → *Add Widget*
(pick "Yandex Speedtest"), or in your `config.toml`:

```toml
[widget.speedtest]
type = "1R0N3k/yandex-speedtest:widget"
```

and add `"speedtest"` to the `end` (or `start`) list of your bar, then:

```sh
noctalia msg config-reload
```

## Usage

- **Left-click** the bar widget — details panel (gauge, tiles, connection info)
- **Right-click** the bar widget — run a new test; the bar widget itself only
  shows the gauge glyph and spins while the test runs, so with the panel
  closed you see the result as a notification or in the tooltip, and with the
  panel open it appears in the panel
- While a test runs, the bar glyph and the panel's refresh button spin in the
  configured test-animation color (default: the palette `primary`)
- The bar tooltip shows download / upload / ping, ISP and the time of the last
  test (or the error of the last failed test)
- From a terminal or keybind:
  `noctalia msg plugin 1R0N3k/yandex-speedtest:service all refresh`

## Configuration

Open **Settings → Plugins → Yandex Speedtest** (the gear on the plugin's row).
The `glyph` option belongs to the widget and is set in the bar widget's own
settings.

| Setting                | Type   | Default   | What it controls                                                                                     |
| ---------------------- | ------ | --------- | ---------------------------------------------------------------------------------------------------- |
| `command`              | string | `internetometer` | Binary used to run the test. Must support `-all -json -lang -timeout`.                                       |
| `timeout_sec`          | int    | `30`      | How long a single test may run (10–300 seconds). Below 30 the measurement can be cut short. |
| `gauge_max`            | int    | `500`     | Download speed that fills the gauge ring completely (50–5000 Mbps).                                |
| `tick_step`            | int    | `100`     | Spacing of the gauge tick marks and labels (5–1000 Mbps). Labels that would collide are dropped, so the scale stays readable even when the step does not divide the maximum evenly. |
| `running_color`        | select | `primary` | Color of the test animation (spinning bar glyph + panel refresh button): `primary`, `secondary`, `tertiary`, `error`, text color (`on_surface`), or `custom`. Palette roles follow the system theme live. |
| `running_color_custom` | color  | `#ff8800` | Hex color used when `running_color` is `custom` (only offered then).                              |
| `glyph` (widget)       | glyph  | `gauge`   | Tabler icon name shown in the bar at rest.                                                          |

Notes:

- Settings changed in the UI are stored in
  `~/.local/state/noctalia/settings.toml` under
  `[plugin_settings."1R0N3k/yandex-speedtest"]` and take priority over the
  defaults in `plugin.toml`.
- The running shell does not notice external edits of `settings.toml`. To
  change a value from a terminal use `noctalia msg config-set` with a quoted
  TOML literal as the value:

  ```sh
  noctalia msg config-set 'plugin_settings."1R0N3k/yandex-speedtest".running_color' '"secondary"'
  ```

- `running_color_custom` takes a hex value (`#rrggbb` / `#rrggbbaa`). Palette
  roles chosen in `running_color` are resolved against the active palette at
  render time, so the animation color tracks theme changes.

## Development

Edits to `.luau` files hot-reload automatically; manifest changes are picked
up after `noctalia msg config-reload`.
