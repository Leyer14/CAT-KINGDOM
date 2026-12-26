# Windows 10/11 x64: воспроизводимая сборка

Цель — стандартная **Godot 4.4.1 stable**, GDScript, GL Compatibility,
Windows 10/11 **x86_64**. Это сборка текущего этапа разработки,
**не объявление полной игры готовой**. Android не является целевой платформой.
Gameplay и GitHub workflows эти инструменты не меняют.

## Подготовка

1. Установить Python **3.10+** и обычную (не .NET) Godot **4.4.1 stable**:
   https://github.com/godotengine/godot/releases/tag/4.4.1-stable
2. В Godot открыть `Editor → Manage Export Templates` и установить шаблоны
   **4.4.1 stable**. Для автоматизации можно скачать официальный
   `Godot_v4.4.1-stable_export_templates.tpz` со страницы выше и выполнить:

   ```powershell
   py godot/tools/windows_export.py install-templates C:\Downloads\Godot_v4.4.1-stable_export_templates.tpz
   ```

   Команда сверяет зафиксированный SHA512 официального архива и извлекает
   **только четыре Windows x64 файла**. Android SDK/JDK/Gradle, keystore,
   Wine и `rcedit` для сборки не нужны. Пользовательские шаблоны не поддерживаются.
   Стандартный каталог на Windows:
   `%APPDATA%\Godot\export_templates\4.4.1.stable`.
   На Linux: `${XDG_DATA_HOME:-$HOME/.local/share}/godot/export_templates/4.4.1.stable`.
   Для установленного рядом с Godot файла `_sc_` (self-contained editor) используйте
   обычную установку: инструмент проверяет именно стандартный каталог шаблонов.

## Проверка и сборка из корня репозитория

Windows PowerShell:

```powershell
py -m unittest discover -s godot/tools -p test_windows_export.py
py godot/tools/windows_export.py build --godot C:\Godot\Godot_v4.4.1-stable_win64.exe --check
py godot/tools/windows_export.py build --godot C:\Godot\Godot_v4.4.1-stable_win64.exe --clean
```

Linux cross-export (создаёт настоящий PE EXE, но **не тестирует Windows**):

```sh
python3 -m unittest discover -s godot/tools -p test_windows_export.py
python3 godot/tools/windows_export.py build --godot /path/to/Godot_v4.4.1-stable_linux.x86_64 --check
python3 godot/tools/windows_export.py build --godot /path/to/Godot_v4.4.1-stable_linux.x86_64 --clean
```

`--check` только проверяет зависимости; следующий запуск с `--clean` заменяет
его пустую выходную папку. Без `--clean` существующая папка не перезаписывается.
Удаление разрешено только внутри стандартного `build/windows-x86_64`.
Для своего `--output` выбирайте новую пустую папку. `--mode debug`
создаёт отладочную сборку и отдельный console wrapper; по умолчанию `release`.
Release здесь — тип экспортного шаблона, **не публикация релиза**.

По умолчанию инструмент:

- проверяет точную версию редактора и наличие соответствующего шаблона;
- импортирует проект, проверяет синтаксис игровых скриптов;
- запускает все `tests/*_test.gd` (обязательны `smoke_test`, `world_test`, `ruins_test`, `input_test`)
  и 120 кадров headless старта в отдельном временном HOME/AppData — реальные
  сохранения не затрагиваются;
- останавливается при ненулевом коде **или** `ERROR` в журнале;
- экспортирует `Windows Desktop x64`, проверяет PE AMD64 и встроенный PCK;
- кладёт EXE, лицензии/атрибуции, инструкцию и `build-info.json` в ZIP.

Результат: `build/windows-x86_64/release/CAT-KINGDOM-windows-x86_64-release.zip`.
Рядом лежат EXE, полный `logs/` и сведения о коммите/dirty-файлах,
контрольные суммы и размер каждого поставляемого файла. Журналы в ZIP не входят.
`--skip-tests` разрешён только как явная непроверенная сборка; это отражается
в `build-info.json`. Собранные файлы не коммитятся.

Воспроизводимость означает зафиксированные версии, конфигурацию и команды.
Побайтовая идентичность EXE между ОС/путями/моментами сборки не заявляется.
Встроенный PCK не требует соседнего файла `.pck`. Подписи сертификатом нет;
SmartScreen может предупреждать о неизвестном издателе. Автоматическое
изменение PE-ресурсов отключено, чтобы cross-export не зависел от Wine/rcedit;
иконка окна задаётся игровым проектом, иконка EXE остаётся иконкой шаблона Godot.

## Состав ресурсов

Preset экспортирует все игровые ресурсы, включая OGG в
`assets/audio/music/loops/`; явно включает JSON биомов, Kenney и
`assets/enemies/*.json`, а также текстовые лицензии и `ASSET_SOURCES.md`.
Исключены `tests/`, `tools/`, `assets/audio/music/masters/` и
`assets/audio/music/source/` — FLAC-мастера, MIDI и партитуры не поставляются.
После интеграции новых ассетов требуется повторная проверка состава пакета.

## Что проверить именно на Windows

Успешный Linux headless/cross-export или Wine **не являются** этой проверкой:

- чистый Windows 10/11 x64: распаковать ZIP в путь с пробелами/кириллицей,
  запустить EXE без установленного Godot;
- проверить GL-драйвер, звук и отсутствие ошибок запуска;
- пройти обычными WASD/стрелками, мышью, F/E/Space/R, Esc и F5/F9;
- проверить UI/клики при изменении окна и масштабировании Windows 100/150/200%;
- сохранить прогресс, полностью закрыть EXE, запустить снова и загрузить;
- проверить лицензии, новые спрайты/JSON и музыку, затем полное прохождение.

Сохранения по текущей конфигурации:
`%APPDATA%\Godot\app_userdata\CAT KINGDOM\cat_kingdom.save`.
Сборка не публикует релизы, не создаёт PR и не сливает ветки.
