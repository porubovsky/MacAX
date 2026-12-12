# MacAX

A small Swift command-line tool for controlling macOS apps through Accessibility and optional single screenshots. Designed for local agents on Macs where starting a screen recording can crash WindowServer. No server, continuous capture, private frameworks or system patches.

Tested on one 2011 iMac running macOS Tahoe with OpenCore Legacy Patcher and a Radeon HD 6750M. This is experimental. It does not repair graphics drivers or change the built-in Computer Use plugin.

## Build and run

Use an interactive Mac desktop with Xcode or Command Line Tools installed.

    git clone https://github.com/porubovsky/MacAX.git
    cd MacAX
    swiftc main.swift Visual.swift -o macax
    ./macax status
    ./macax authorize

Grant Accessibility only to a trusted requesting app in System Settings → Privacy & Security. Rerun status. Revoke access there when finished. Listing apps works without this permission.

## Start with Accessibility

    ./macax apps
    ./macax tree com.apple.finder

Read the focused window of a running app by bundle ID. The tree shows roles, titles, descriptions, identifiers and static text. It omits secure text fields but may contain other private information. Traversal stops at 24 levels or 800 visited elements.

For the following examples substitute values from your own tree. The target must be in front. Actions require a unique match within the traversed nodes.

    ./macax set BUNDLE AXTextField 'Field identifier' 'Hello'
    ./macax press BUNDLE AXButton 'Button title'

Set replaces the field value. Never pass secrets as command arguments. Read the tree again to verify changes.

## Optional screenshot and click

Only try this if single screenshots already work reliably. macOS may require Screen & System Audio Recording permission for a still. Skip this feature if capture is unsafe on your machine.

    ./macax shot BUNDLE

This runs /usr/sbin/screencapture once for the foreground window rectangle on the main display. Keep the window still and unobstructed. Overlays, transparent areas and notifications may expose unrelated content. The first output line is a local temporary PNG path. Delete the file after use. The second line gives bounds in screen points and bitmap dimensions. Example from a test window:

    frame=800,233,320,152 pixels=320x152
    ./macax click BUNDLE 800,233,320,152 160 92

Use the current frame and offsets from its top left. On scaled displays multiply image X by frame width / pixel width and Y by frame height / pixel height, rounding down. The tool checks bounds, focus, process and Accessibility ancestry before posting a left click. It can reject custom views. A matching frame cannot detect changed content. Review the target before clicking and verify the result afterwards.

## Для русскоязычных пользователей

Соберите программу по инструкции выше. Сначала проверьте доступ через status, затем выберите приложение через apps и прочитайте его окно через tree. Для обычных кнопок используйте press, для текстовых полей — set. Утилита работает локально. Подключать её к агенту нужно через доступ к терминалу.

Команда shot делает один снимок прямоугольника активного окна. Используйте её только там, где одиночные снимки работают стабильно. Закройте уведомления и перекрывающие окна. Удалите PNG после проверки. Команда click принимает идентификатор приложения, четыре числа из frame через запятую и две координаты в экранных точках от левого верхнего угла окна. Если окно переместилось, сделайте новый снимок.

Please report the Mac model, macOS version, display scale and failing command in issues. Remove personal data and avoid posting raw window trees or desktop images.

## Scroll, shortcuts and drag

Use frame to get the current window rectangle without a screenshot. Bring the target to the front first. Replace BUNDLE with its identifier.

    rect=$(./macax frame BUNDLE)
    ./macax scroll BUNDLE "$rect" 100 100 0 -120
    ./macax drag BUNDLE "$rect" 80 90 280 180
    ./macax key BUNDLE cmd+shift+z

Scroll takes local X Y followed by horizontal and vertical pixel deltas (±2000, positive left/up). Drag takes start X Y and end X Y in the same window. If a location check fails mid-drag, MacAX releases at the last checked point. This may leave a partial change.

Shortcuts use US physical key positions. Combine cmd, ctrl, option and shift with one letter, digit, arrow (left/right/up/down), enter, tab, space, esc, backspace, delete, home, end, pageup or pagedown. Input events are system-wide after the focus check. System shortcuts can affect other apps. Keep focus stable and avoid recording shortcuts.

After building, run bash tests/check.sh from the repository root. This opens a temporary test window and posts real input events. Leave it focused until the test finishes. No screenshot is needed.

По-русски — frame возвращает границы окна без снимка. Команда scroll принимает точку и смещения по двум осям, drag — начальную и конечную точки, key — сочетание клавиш. До завершения команды не меняйте активное окно. Системные сочетания могут затронуть другие приложения.
