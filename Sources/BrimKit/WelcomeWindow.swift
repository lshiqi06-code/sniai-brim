import AppKit
import BrimCore
import SwiftUI

/// 第一次打开 brim：一句话说清 brim 是什么，带着用户打开“辅助功能”，再建第一个收纳格。
///
/// 收纳格要等用户点了“开始整理”才建（见 MenuBarStash.setUpFirstBox）：那时已经有“辅助功能”、读过一遍菜单栏，
/// 才知道有哪些图标、哪些应用的菜单读不出来（这类先显示在菜单栏上）。在那之前 brim 不隐藏任何图标，
/// 用户看说明的时候菜单栏不会突然变空。
@MainActor
final class WelcomeWindow {
    static weak var shared: WelcomeWindow?

    private let stash: MenuBarStash
    private var window: NSWindow?

    init(stash: MenuBarStash) {
        self.stash = stash
        Self.shared = self
    }

    func show() {
        if window == nil {
            let w = NSWindow(contentRect: .zero, styleMask: [.titled, .closable, .fullSizeContentView],
                             backing: .buffered, defer: false)
            w.title = "brim"
            w.titleVisibility = .hidden
            w.titlebarAppearsTransparent = true
            w.isMovableByWindowBackground = true
            w.isReleasedWhenClosed = false
            w.identifier = NSUserInterfaceItemIdentifier("brim.welcome")
            w.contentView = NSHostingView(rootView: WelcomeView(stash: stash) { [weak self] in self?.stash.setUpFirstBox() })
            w.setContentSize(w.contentView!.fittingSize)
            w.center()
            window = w
        }
        // 新版 macOS 不让后台应用自己抢到最前面，和设置窗口一样先摆到最前，再让它能接收按键
        NSApp.activate()
        window?.orderFrontRegardless()
        window?.makeKey()
    }

    func close() { window?.close() }
}

private struct WelcomeView: View {
    let stash: MenuBarStash
    let start: () -> Void

    /// 不在“应用程序”里就多一步：移过去时 brim 会从那里重新打开，欢迎窗口在新的那份里接着显示
    private var needsMove: Bool { !AppLocation.isInApplications && MenuBarRestriction.isAvailable }

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack(spacing: 14) {
                Image(nsImage: NSApp.applicationIconImage)
                    .resizable()
                    .frame(width: 56, height: 56)
                VStack(alignment: .leading, spacing: 3) {
                    Text(L("欢迎使用 brim", "Welcome to brim")).font(.title2.weight(.semibold))
                    Text(L("把菜单栏上的图标放进你自己建的收纳格。", "Put your menu bar icons into boxes you set up yourself."))
                        .foregroundStyle(.secondary)
                }
            }

            Text(L("点开一个收纳格，里面的图标都在；点其中一个，它的菜单直接从收纳格下面弹出来，菜单栏不会跳动。",
                   "Open a box and its icons are all there. Click one and its menu opens right under the box. The menu bar doesn't jump."))
                .font(.callout)
                .fixedSize(horizontal: false, vertical: true)

            GroupBox {
                VStack(spacing: 0) {
                    if needsMove {
                        step(1, done: false,
                             title: L("移到“应用程序”文件夹", "Move to Applications"),
                             detail: L("隐藏图标需要 brim 安装在“应用程序”文件夹中。", "brim must be in the Applications folder to hide icons.")) {
                            Button(L("移到“应用程序”", "Move to Applications")) { AppLocation.offerMoveIfNeeded() }
                        }
                        Divider()
                    }
                    step(needsMove ? 2 : 1, done: stash.trusted,
                         title: L("允许 brim 使用“辅助功能”", "Allow brim to use Accessibility"),
                         detail: L("用来读取菜单栏上有哪些图标，并在你点击时替你打开它们的菜单。",
                                   "brim uses it to see which icons are in the menu bar and to open their menus when you click them.")) {
                        Button(L("前往打开", "Turn On…")) {
                            PermissionGuide.show(.accessibility) { [stash] in
                                stash.recheckPermission()
                                WelcomeWindow.shared?.show()
                            }
                        }
                    }
                    Divider()
                    step(needsMove ? 3 : 2, done: false,
                         title: L("建第一个收纳格", "Make your first box"),
                         detail: L("其他应用的图标会先放进一个“收纳”格并隐藏，菜单读不出来的应用继续显示在菜单栏上。之后在整理页里按自己的习惯调整。",
                                   "Icons from other apps go into a box called Stash and are hidden. Apps whose menus brim can't read stay in the menu bar. You can rearrange everything on the next page.")) {
                        Button(L("开始整理", "Get Started"), action: start)
                            .buttonStyle(.borderedProminent)
                            .disabled(!stash.trusted || needsMove)
                    }
                }
            }

            Text(L("苹果自己的图标（控制中心、输入法等）不会被隐藏。退出 brim 后，菜单栏马上还原。",
                   "Apple's own icons, like Control Center and input sources, are never hidden. When brim quits, the menu bar goes straight back to how it was."))
                .font(.caption)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.horizontal, 24)
        .padding(.top, 20)
        .padding(.bottom, 22)
        .frame(width: 480)
        .animation(.default, value: stash.trusted)
    }

    private func step(_ n: Int, done: Bool, title: String, detail: String,
                      @ViewBuilder action: () -> some View) -> some View {
        HStack(alignment: .center, spacing: 12) {
            Group {
                if done {
                    Image(systemName: "checkmark.circle.fill").font(.system(size: 20)).foregroundStyle(.green)
                } else {
                    Text("\(n)").font(.callout.weight(.semibold)).monospacedDigit()
                        .frame(width: 22, height: 22)
                        .background(Circle().fill(.quaternary))
                }
            }
            .frame(width: 24)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.body.weight(.medium))
                Text(detail).font(.callout).foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 8)
            if done {
                Text(L("已打开", "On")).foregroundStyle(.secondary)
            } else {
                action()
            }
        }
        .padding(.vertical, 10)
        .padding(.horizontal, 6)
    }
}
