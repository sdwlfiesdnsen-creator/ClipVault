# ClipVault 📎

Clipboard history for macOS that lives in your menu bar. Click the paperclip — get everything you've copied, beautifully.

История буфера обмена для macOS в меню-баре. Клик по скрепке — и всё, что ты копировал, под рукой.

![macOS 14+](https://img.shields.io/badge/macOS-14%2B-blue) ![Swift](https://img.shields.io/badge/Swift-5.9%2B-orange) ![License: MIT](https://img.shields.io/badge/License-MIT-green)

## Features / Возможности

- 📝 Text, 🔗 links, 🖼 images & screenshots, 📁 files from Finder
- ⌘⇧V global hotkey / глобальный хоткей
- Full keyboard control: arrows, Enter, ⌘1–⌘9 / полное управление с клавиатуры
- 📌 Pin frequent items — they survive Clear / пины переживают очистку
- Drag & drop straight into documents / перетаскивание прямо в документы
- Site favicons for links, monospaced code preview / фавиконки у ссылок, код выглядит как код
- Today / Yesterday sections / группировка по времени
- ✨ Siri-style animated glow border (toggleable) / неоновая рамка с тумблером
- Instant search / мгновенный поиск
- Click to copy again / клик — и элемент снова в буфере
- Image previews and real file icons / превью картинок и настоящие иконки файлов
- Right-click: open link, reveal in Finder, delete / контекстное меню
- Skips passwords copied from password managers / не сохраняет пароли из менеджеров паролей
- History survives restarts (stored locally, nothing leaves your Mac) / история переживает перезагрузку, всё хранится только на твоём маке
- No Dock icon, native look / без иконки в Dock, целиком нативный интерфейс

## Install / Установка

**One command / одной командой** — paste into Terminal:

```
curl -fsSL https://raw.githubusercontent.com/sdwlfiesdnsen-creator/ClipVault/main/install.sh | bash
```

That's it — the paperclip appears in the menu bar. Press ⌘⇧V anywhere.

<details>
<summary>Manual install / вручную</summary>

1. Download [the latest release](https://github.com/sdwlfiesdnsen-creator/ClipVault/releases/latest/download/ClipVault.zip), unzip
2. Drag ClipVault.app to Applications
3. Run once in Terminal (the app is not notarized):
   `xattr -cr /Applications/ClipVault.app`
4. Open ClipVault from Applications

</details>

<details>
<summary>Build from source / собрать из кода</summary>

```
git clone https://github.com/sdwlfiesdnsen-creator/ClipVault.git
cd ClipVault && bash build.sh
cp -R ClipVault.app /Applications/ && open /Applications/ClipVault.app
```

Requires Xcode Command Line Tools (`xcode-select --install`).

</details>

## Downloaded a zip instead of building? / Скачал готовый zip?

macOS will complain the app is "damaged" because it isn't notarized. Fix:

macOS скажет, что приложение «повреждено», потому что оно не нотаризовано. Лечится одной командой:

```bash
xattr -cr /Applications/ClipVault.app
```

### Start at login / Автозапуск

System Settings → General → Login Items → «+» → ClipVault.

Настройки → Основные → Объекты входа → «+» → ClipVault.

## Where data lives / Где лежат данные

`~/Library/Application Support/ClipVault/` — JSON history + images. Delete the folder to wipe everything.

## License

MIT
