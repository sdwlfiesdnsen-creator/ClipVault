import AppKit
import SwiftUI

// MARK: - Панель

/// Своё окно вместо NSPopover: на macOS 26 popover у статус-иконок
/// позиционируется криво (уезжает за меню-бар и островок камеры).
/// Панель ставим руками — всегда под меню-баром, по правому краю иконки.
final class FloatingPanel: NSPanel {
    var onClose: (() -> Void)?

    init(contentRect: NSRect) {
        super.init(contentRect: contentRect,
                   styleMask: [.borderless, .nonactivatingPanel],
                   backing: .buffered, defer: false)
        isOpaque = false
        backgroundColor = .clear
        hasShadow = true
        level = .popUpMenu
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        isMovable = false
        hidesOnDeactivate = false
    }

    override var canBecomeKey: Bool { true }

    // Esc закрывает
    override func cancelOperation(_ sender: Any?) { onClose?() }

    // Кликнули куда-то ещё — панель потеряла фокус, закрываемся
    override func resignKey() {
        super.resignKey()
        onClose?()
    }
}

// MARK: - Корневой SwiftUI-слой: неон + контент

struct PanelRoot: View {
    @ObservedObject var store: ClipStore
    let watcher: ClipboardWatcher
    let glowMargin: CGFloat
    let cornerRadius: CGFloat
    var close: () -> Void

    @AppStorage("glowEnabled") private var glowEnabled = true

    var body: some View {
        ZStack {
            if glowEnabled {
                SiriGlow(cornerRadius: cornerRadius)
                    .padding(glowMargin)
            } else {
                // без неона — обычная тонкая кромка, чтобы панель не теряла контур
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .stroke(Color.primary.opacity(0.15), lineWidth: 1)
                    .padding(glowMargin)
                    .allowsHitTesting(false)
            }
            HistoryView(store: store, watcher: watcher, closePopover: close)
                .padding(glowMargin)
        }
    }
}

// MARK: - App

final class AppDelegate: NSObject, NSApplicationDelegate {
    private var statusItem: NSStatusItem!
    private var panel: FloatingPanel!
    private let store = ClipStore()
    private var watcher: ClipboardWatcher!
    private let hotKey = HotKeyManager()

    /// Размер видимой панели с контентом
    private let contentSize = NSSize(width: 360, height: 480)
    /// Прозрачные поля вокруг — в них выходит внешняя половина неоновой линии
    private let glowMargin: CGFloat = 4
    private let cornerRadius: CGFloat = 14
    private var windowSize: NSSize {
        NSSize(width: contentSize.width + glowMargin * 2,
               height: contentSize.height + glowMargin * 2)
    }
    private var lastClose = Date.distantPast

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)

        watcher = ClipboardWatcher(store: store)
        watcher.start()

        // ⌘⇧V из любого приложения
        hotKey.onPress = { [weak self] in self?.togglePanel() }
        hotKey.register()

        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        if let button = statusItem.button {
            button.image = NSImage(systemSymbolName: "paperclip",
                                   accessibilityDescription: "ClipVault")
            button.action = #selector(togglePanel)
            button.target = self
        }

        panel = FloatingPanel(contentRect: NSRect(origin: .zero, size: windowSize))
        panel.onClose = { [weak self] in self?.hidePanel() }

        let container = NSView(frame: NSRect(origin: .zero, size: windowSize))

        // Блюр фона в стилистике системных попапов — с отступом под свечение
        let effect = NSVisualEffectView(frame: NSRect(x: glowMargin, y: glowMargin,
                                                      width: contentSize.width,
                                                      height: contentSize.height))
        effect.material = .popover
        effect.blendingMode = .behindWindow
        effect.state = .active
        effect.wantsLayer = true
        effect.layer?.cornerRadius = cornerRadius
        effect.layer?.cornerCurve = .continuous
        effect.layer?.masksToBounds = true
        container.addSubview(effect)

        // SwiftUI поверх всего окна: неоновая рамка по полям + контент по центру
        let hosting = NSHostingView(
            rootView: PanelRoot(store: store, watcher: watcher,
                                glowMargin: glowMargin, cornerRadius: cornerRadius) { [weak self] in
                self?.hidePanel()
            }
        )
        hosting.frame = container.bounds
        hosting.autoresizingMask = [.width, .height]
        container.addSubview(hosting)

        panel.contentView = container
    }

    @objc private func togglePanel() {
        if panel.isVisible {
            hidePanel()
        } else if Date().timeIntervalSince(lastClose) > 0.25 {
            // Клик по иконке при открытой панели: resignKey уже закрыл её
            // миллисекунды назад — не открывать снова, иначе панель «не закрыть».
            showPanel()
        }
    }

    private func showPanel() {
        guard let button = statusItem.button,
              let buttonWindow = button.window,
              let screen = buttonWindow.screen ?? NSScreen.main else { return }

        // visibleFrame не включает меню-бар, поэтому maxY — это его нижняя кромка.
        // Панель (без учёта прозрачных полей) ставим на 6pt ниже.
        let visible = screen.visibleFrame
        let iconFrame = buttonWindow.frame

        var x = iconFrame.midX - windowSize.width / 2
        x = min(x, visible.maxX - windowSize.width - 8 + glowMargin)
        x = max(x, visible.minX + 8 - glowMargin)
        let y = visible.maxY - windowSize.height - 6 + glowMargin

        panel.setFrame(NSRect(x: x, y: y, width: windowSize.width, height: windowSize.height),
                       display: true)
        panel.makeKeyAndOrderFront(nil)
        NotificationCenter.default.post(name: .clipVaultShown, object: nil)
        // Белая полоска по нижней кромке: тень окна считается по старому
        // непрозрачному контуру. Пересчёт после показа убирает артефакт.
        DispatchQueue.main.async { [weak self] in
            self?.panel.invalidateShadow()
        }
    }

    private func hidePanel() {
        guard panel.isVisible else { return }
        lastClose = Date()
        panel.orderOut(nil)
    }
}

let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
app.run()
