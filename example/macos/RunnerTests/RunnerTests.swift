import Cocoa
import FlutterMacOS
import Sparkle
import XCTest
@testable import Trail_Development

private final class CloseTrackingMainFlutterWindow: MainFlutterWindow {
  private(set) var didRequestCloseConfirmation = false

  override func shouldCloseWindowAfterConfirmation() -> Bool {
    didRequestCloseConfirmation = true
    return false
  }
}

private final class ConfirmedCloseTrackingMainFlutterWindow: MainFlutterWindow {
  private(set) var terminationRequestCount = 0

  override func shouldCloseWindowAfterConfirmation() -> Bool {
    return true
  }

  override func requestApplicationTermination() {
    terminationRequestCount += 1
  }
}

private final class DragTrackingMainFlutterWindow: MainFlutterWindow {
  private(set) var performedDragEvent: NSEvent?
  private(set) var movableDuringPerformDrag: Bool?

  override func performDrag(with event: NSEvent) {
    performedDragEvent = event
    movableDuringPerformDrag = isMovable
  }
}

private final class ChromeMouseTrackingController: NSViewController {
  var received: [NSEvent] = []
  override func mouseDown(with event: NSEvent) { received.append(event) }
  override func mouseDragged(with event: NSEvent) { received.append(event) }
  override func mouseUp(with event: NSEvent) { received.append(event) }
}

private final class TransparentChromeView: NSView {
  override func hitTest(_ point: NSPoint) -> NSView? { nil }
}

class RunnerTests: XCTestCase {

  // This is a test-host scheduling budget, not the application's shutdown
  // timeout. Quit tests inject and manually fire the native timeout themselves.
  // Stop a test after a missed callback so subsequent phases cannot consume
  // stale callbacks or over-fulfill another phase's expectation.
  private func waitForCallbacks(
    _ expectations: [XCTestExpectation],
    file: StaticString = #filePath,
    line: UInt = #line
  ) -> Bool {
    let result = XCTWaiter.wait(for: expectations, timeout: 5)
    XCTAssertEqual(result, .completed, file: file, line: line)
    return result == .completed
  }

  override func tearDown() {
    AppDelegate.suppressNextLastWindowTerminate = false
    AppDelegate.suppressNextTerminateConfirmation = false
    super.tearDown()
  }

  func testUpdatesRejectDevelopmentBuildsAndMissingSigningKeys() {
    let valid: [String: Any] = [
      "SUPublicEDKey": Data(repeating: 1, count: 32).base64EncodedString(),
      "SUFeedURL": "https://github.com/robinfai/ianvs-terminal/releases/latest/download/appcast.xml",
    ]
    XCTAssertNil(SoftwareUpdateController.configurationError(info: valid, bundleIdentifier: "work.ianvs.trail"))
    XCTAssertNotNil(SoftwareUpdateController.configurationError(info: valid, bundleIdentifier: "work.ianvs.trail.development"))
    XCTAssertNotNil(SoftwareUpdateController.configurationError(info: [:], bundleIdentifier: "work.ianvs.trail"))
  }

  func testUpdatesRejectInsecureFeedExceptForIsolatedLoopbackFixture() {
    let validKey = Data(repeating: 1, count: 32).base64EncodedString()
    for feed in ["http://example.com/appcast.xml", "file:///tmp/appcast.xml", "https://user:secret@example.com/feed"] {
      XCTAssertNotNil(SoftwareUpdateController.configurationError(
        info: ["SUPublicEDKey": validKey, "SUFeedURL": feed], bundleIdentifier: "work.ianvs.trail"
      ))
    }
    let local: [String: Any] = ["SUPublicEDKey": validKey, "SUFeedURL": "http://127.0.0.1:9123/appcast.xml"]
    XCTAssertNotNil(SoftwareUpdateController.configurationError(info: local, bundleIdentifier: "work.ianvs.trail"))
    XCTAssertNil(SoftwareUpdateController.configurationError(info: local, bundleIdentifier: "work.ianvs.trail.update-test"))
  }

  func testUpdateRelaunchYieldsBeforeRequestingTermination() throws {
    let updater = SPUStandardUpdaterController(
      startingUpdater: false, updaterDelegate: nil, userDriverDelegate: nil
    ).updater
    let item = try XCTUnwrap(SUAppcastItem(dictionary: [
      "title": "Trail 2", "sparkle:version": "2",
      "enclosure": ["url": "https://example.com/Trail.zip", "sparkle:version": "2"],
    ]))
    let delegate = SoftwareUpdateController()
    let didResume = expectation(description: "relaunch resumes asynchronously")
    var resumed = false
    XCTAssertTrue(delegate.updater(
      updater, shouldPostponeRelaunchForUpdate: item, untilInvokingBlock: {
        resumed = true
        didResume.fulfill()
      }
    ))
    XCTAssertFalse(resumed, "Quit confirmation must not run inside Sparkle's button action")
    guard waitForCallbacks([didResume]) else { return }
    XCTAssertTrue(resumed)
  }

  func testExample() {
    // If you add code to the Runner application, consider adding tests here.
    // See https://developer.apple.com/documentation/xctest for more information about using XCTest.
  }

  func testApplicationDidFinishLaunchingDoesNotCallMissingSuperclassSelector() {
    let delegate = AppDelegate()

    delegate.applicationDidFinishLaunching(
      Notification(name: NSApplication.didFinishLaunchingNotification)
    )
  }

  func testDartShutdownMessageRequiresExplicitSafeTerminationContract() {
    XCTAssertEqual(
      DartShutdownSafety.fromPlatformResult([
        "completed": true,
        "timedOut": false,
        "safeToTerminate": true,
        "unsafeToTerminate": false,
      ]),
      .safeToTerminate
    )
    XCTAssertEqual(
      DartShutdownSafety.fromPlatformResult([
        "completed": false,
        "timedOut": true,
        "safeToTerminate": false,
        "unsafeToTerminate": true,
      ]),
      .unsafeToTerminate(.dartTimedOut)
    )
    XCTAssertEqual(
      DartShutdownSafety.fromPlatformResult([
        "completed": true,
        "timedOut": false,
      ]),
      .unsafeToTerminate(.invalidResponse)
    )
  }

  func testTimedOutPendingShutdownCancelsQuitAndAFutureQuitCanRetry() {
    let delegate = AppDelegate()
    let app = NSApplication.shared
    var shutdownRequests: [(DartShutdownSafety) -> Void] = []
    var replies: [Bool] = []
    var scheduledTimeouts: [() -> Void] = []
    let firstRequest = expectation(description: "first Dart shutdown request")
    let firstReply = expectation(description: "first termination reply")

    delegate.dartShutdownRequestOverride = { _, completion in
      shutdownRequests.append(completion)
      if shutdownRequests.count == 1 {
        firstRequest.fulfill()
      }
    }
    delegate.terminationReplyOverride = { _, shouldTerminate in
      replies.append(shouldTerminate)
      if replies.count == 1 {
        firstReply.fulfill()
      }
    }
    delegate.shutdownTimeoutSchedulerOverride = { _, handler in
      scheduledTimeouts.append(handler)
      return DispatchWorkItem {}
    }
    delegate.unsafeTerminationConfirmationOverride = { _ in false }

    AppDelegate.suppressNextTerminateConfirmation = true
    XCTAssertEqual(delegate.applicationShouldTerminate(app), .terminateLater)
    guard waitForCallbacks([firstRequest]) else { return }

    // A pending recording keeps the Dart result unsafe. The native timeout
    // must cancel this quit instead of destroying the Flutter engine.
    scheduledTimeouts.first?()
    guard waitForCallbacks([firstReply]) else { return }
    XCTAssertEqual(replies, [false])
    XCTAssertFalse(AppDelegate.suppressNextTerminateConfirmation)
    XCTAssertFalse(AppDelegate.suppressNextLastWindowTerminate)

    let secondRequest = expectation(description: "retry Dart shutdown request")
    let secondReply = expectation(description: "retry termination reply")
    delegate.dartShutdownRequestOverride = { _, completion in
      shutdownRequests.append(completion)
      secondRequest.fulfill()
    }
    delegate.terminationReplyOverride = { _, shouldTerminate in
      replies.append(shouldTerminate)
      secondReply.fulfill()
    }
    AppDelegate.suppressNextTerminateConfirmation = true
    XCTAssertEqual(delegate.applicationShouldTerminate(app), .terminateLater)
    guard waitForCallbacks([secondRequest]) else { return }

    let staleAttemptDrained = expectation(
      description: "stale termination attempt callbacks drained"
    )
    shutdownRequests.first?(.safeToTerminate)
    scheduledTimeouts.first?()
    DispatchQueue.main.async {
      staleAttemptDrained.fulfill()
    }
    guard waitForCallbacks([staleAttemptDrained]) else { return }
    XCTAssertEqual(replies, [false])

    shutdownRequests.last?(.safeToTerminate)
    guard waitForCallbacks([secondReply]) else { return }

    XCTAssertEqual(shutdownRequests.count, 2)
    XCTAssertEqual(replies, [false, true])
  }

  func testDartTimedOutReplyCancelsQuitWithoutWaitingForNativeFallback() {
    let delegate = AppDelegate()
    let app = NSApplication.shared
    var reply: Bool?
    let request = expectation(description: "Dart shutdown request")
    let didReply = expectation(description: "termination reply")

    delegate.dartShutdownRequestOverride = { _, completion in
      request.fulfill()
      completion(.unsafeToTerminate(.dartTimedOut))
    }
    delegate.terminationReplyOverride = { _, shouldTerminate in
      reply = shouldTerminate
      didReply.fulfill()
    }
    delegate.shutdownTimeoutSchedulerOverride = { _, _ in DispatchWorkItem {} }
    delegate.unsafeTerminationConfirmationOverride = { reason in
      XCTAssertEqual(reason, .dartTimedOut)
      return false
    }

    AppDelegate.suppressNextTerminateConfirmation = true
    XCTAssertEqual(delegate.applicationShouldTerminate(app), .terminateLater)
    guard waitForCallbacks([request, didReply]) else { return }

    XCTAssertEqual(reply, false)
    XCTAssertFalse(AppDelegate.suppressNextTerminateConfirmation)
  }

  func testUnsafeDartResultOnlyTerminatesAfterExplicitSecondConfirmation() {
    let delegate = AppDelegate()
    let app = NSApplication.shared
    var reply: Bool?
    let request = expectation(description: "Dart shutdown request")
    let didReply = expectation(description: "termination reply")

    delegate.dartShutdownRequestOverride = { _, completion in
      request.fulfill()
      completion(.unsafeToTerminate(.dartRejectedTermination))
    }
    delegate.terminationReplyOverride = { _, shouldTerminate in
      reply = shouldTerminate
      didReply.fulfill()
    }
    delegate.shutdownTimeoutSchedulerOverride = { _, _ in DispatchWorkItem {} }
    delegate.unsafeTerminationConfirmationOverride = { reason in
      XCTAssertEqual(reason, .dartRejectedTermination)
      return true
    }

    AppDelegate.suppressNextTerminateConfirmation = true
    XCTAssertEqual(delegate.applicationShouldTerminate(app), .terminateLater)
    guard waitForCallbacks([request, didReply]) else { return }
    XCTAssertEqual(reply, true)
  }

  func testMainWindowCloseIsCancelledBeforeTheWindowCloses() {
    let window = CloseTrackingMainFlutterWindow()

    window.installWindowCloseConfirmationDelegate()

    XCTAssertTrue(window.delegate === window)
    XCTAssertFalse(window.windowShouldClose(window))
    XCTAssertTrue(window.didRequestCloseConfirmation)
  }

  func testConfirmedMainWindowCloseKeepsFlutterAliveAndRequestsAppTermination() {
    let window = ConfirmedCloseTrackingMainFlutterWindow()

    window.installWindowCloseConfirmationDelegate()

    XCTAssertFalse(window.windowShouldClose(window))
    XCTAssertEqual(window.terminationRequestCount, 1)
    XCTAssertTrue(AppDelegate.suppressNextTerminateConfirmation)
    AppDelegate.suppressNextTerminateConfirmation = false
  }

  func testTerminalFolderFileMenuIsStandardAndIdempotent() throws {
    let window = MainFlutterWindow()
    let mainMenu = NSMenu(title: "Main Menu")
    mainMenu.addItem(NSMenuItem(title: "Trail", action: nil, keyEquivalent: ""))

    window.bindNativeTerminalFolderMenuItem(in: mainMenu)
    window.bindNativeTerminalFolderMenuItem(in: mainMenu)

    let fileItems = mainMenu.items.filter { $0.title == "File" }
    let fileItem = try XCTUnwrap(fileItems.first)
    let openItems = try XCTUnwrap(fileItem.submenu).items.filter {
      $0.title == "New Tab at Folder…"
    }
    let openItem = try XCTUnwrap(openItems.first)
    XCTAssertEqual(fileItems.count, 1)
    XCTAssertEqual(openItems.count, 1)
    XCTAssertEqual(openItem.keyEquivalent, "o")
    XCTAssertEqual(openItem.keyEquivalentModifierMask, [.command])
    XCTAssertTrue(openItem.target === window)
    XCTAssertEqual(openItem.action, #selector(MainFlutterWindow.openTerminalAtFolder(_:)))
  }

  func testSettingsMenuIsEnabledStandardAndIdempotent() throws {
    let window = MainFlutterWindow()
    let mainMenu = NSMenu(title: "Main Menu")
    let appMenuItem = NSMenuItem(
      title: "Trail",
      action: nil,
      keyEquivalent: ""
    )
    let appMenu = NSMenu(title: "Trail")
    appMenu.addItem(
      NSMenuItem(title: "About Trail", action: nil, keyEquivalent: "")
    )
    appMenu.addItem(
      NSMenuItem(title: "Preferences…", action: nil, keyEquivalent: ",")
    )
    appMenuItem.submenu = appMenu
    mainMenu.addItem(appMenuItem)

    window.bindNativeSettingsMenuItem(in: mainMenu)
    window.bindNativeSettingsMenuItem(in: mainMenu)

    let settingsItems = appMenu.items.filter { $0.title == "Settings…" }
    let settingsItem = try XCTUnwrap(settingsItems.first)
    XCTAssertEqual(settingsItems.count, 1)
    XCTAssertEqual(settingsItem.keyEquivalent, ",")
    XCTAssertEqual(settingsItem.keyEquivalentModifierMask, [.command])
    XCTAssertTrue(settingsItem.isEnabled)
    XCTAssertTrue(settingsItem.target === window)
    XCTAssertEqual(
      settingsItem.action,
      #selector(MainFlutterWindow.openSettings(_:))
    )
  }

  func testEditingMenuRoutesFlutterOwnedActionsThroughTheWindow() throws {
    let window = MainFlutterWindow()
    let mainMenu = NSMenu(title: "Main Menu")
    let editMenuItem = NSMenuItem(title: "Edit", action: nil, keyEquivalent: "")
    let editMenu = NSMenu(title: "Edit")
    editMenu.addItem(NSMenuItem(title: "Paste", action: nil, keyEquivalent: "v"))
    editMenu.addItem(
      NSMenuItem(title: "Paste and Match Style", action: nil, keyEquivalent: "V")
    )
    editMenu.addItem(NSMenuItem(title: "Select All", action: nil, keyEquivalent: "a"))
    editMenuItem.submenu = editMenu
    mainMenu.addItem(editMenuItem)

    window.bindNativeEditingMenuItems(in: mainMenu)
    window.bindNativeEditingMenuItems(in: mainMenu)

    let pasteItem = try XCTUnwrap(editMenu.items.first { $0.title == "Paste" })
    let plainPasteItem = try XCTUnwrap(
      editMenu.items.first { $0.title == "Paste and Match Style" }
    )
    let selectAllItem = try XCTUnwrap(editMenu.items.first { $0.title == "Select All" })
    XCTAssertTrue(pasteItem.target === window)
    XCTAssertEqual(pasteItem.action, #selector(MainFlutterWindow.paste(_:)))
    XCTAssertTrue(plainPasteItem.target === window)
    XCTAssertEqual(
      plainPasteItem.action,
      #selector(MainFlutterWindow.pasteAsPlainText(_:))
    )
    XCTAssertTrue(selectAllItem.target === window)
    XCTAssertEqual(selectAllItem.action, #selector(MainFlutterWindow.selectAll(_:)))
    XCTAssertEqual(selectAllItem.keyEquivalent, "a")
    XCTAssertEqual(selectAllItem.keyEquivalentModifierMask, [.command])
  }

  func testTerminalSessionFileMenuUsesRequestedShortcutsAndIsIdempotent() throws {
    let window = MainFlutterWindow()
    let mainMenu = NSMenu(title: "Main Menu")
    mainMenu.addItem(NSMenuItem(title: "Trail", action: nil, keyEquivalent: ""))

    window.bindNativeTerminalSessionMenuItems(in: mainMenu)
    window.bindNativeTerminalSessionMenuItems(in: mainMenu)

    let fileMenu = try XCTUnwrap(mainMenu.items.first { $0.title == "File" }?.submenu)
    let localItems = fileMenu.items.filter { $0.title == "New Tab" }
    let sshItems = fileMenu.items.filter { $0.title == "New SSH Session…" }
    let localItem = try XCTUnwrap(localItems.first)
    let sshItem = try XCTUnwrap(sshItems.first)

    XCTAssertEqual(localItems.count, 1)
    XCTAssertEqual(localItem.keyEquivalent, "t")
    XCTAssertEqual(localItem.keyEquivalentModifierMask, [.command])
    XCTAssertTrue(localItem.target === window)
    XCTAssertEqual(localItem.action, #selector(MainFlutterWindow.openNewTab(_:)))

    XCTAssertEqual(sshItems.count, 1)
    XCTAssertEqual(sshItem.keyEquivalent, "t")
    XCTAssertEqual(sshItem.keyEquivalentModifierMask, [.command, .shift])
    XCTAssertTrue(sshItem.target === window)
    XCTAssertEqual(sshItem.action, #selector(MainFlutterWindow.openSshSession(_:)))

    let closeItems = fileMenu.items.filter { $0.title == "Close Tab" }
    let closeItem = try XCTUnwrap(closeItems.first)
    XCTAssertEqual(closeItems.count, 1)
    XCTAssertEqual(closeItem.keyEquivalent, "w")
    XCTAssertEqual(closeItem.keyEquivalentModifierMask, [.command])
    XCTAssertTrue(closeItem.target === window)
    XCTAssertEqual(closeItem.action, #selector(MainFlutterWindow.closeTerminalTab(_:)))
  }

  func testMainWindowFrameUsesStableAutosaveName() {
    XCTAssertEqual(
      MainFlutterWindow.mainWindowFrameAutosaveName,
      "IanvsTerminalMainWindow"
    )
  }

  func testMainWindowChromeRestoresFrameAfterApplyingFullSizeStyle() throws {
    let autosaveName = "RunnerTests.MainWindow.\(UUID().uuidString)"
    defer { NSWindow.removeFrame(usingName: autosaveName) }
    let screen = try XCTUnwrap(NSScreen.main)
    // AppKit restores onto the current main screen. Keep the saved fixture on
    // that screen too, including when its desktop origin is negative.
    let visibleFrame = screen.visibleFrame
    let styleMask: NSWindow.StyleMask = [
      .titled,
      .closable,
      .miniaturizable,
      .resizable,
    ]
    let seedWindow = NSWindow(
      contentRect: NSRect(x: 0, y: 0, width: 720, height: 480),
      styleMask: styleMask,
      backing: .buffered,
      defer: false
    )
    seedWindow.setFrame(
      NSRect(x: visibleFrame.minX + 40, y: visibleFrame.minY + 40,
             width: min(920, visibleFrame.width - 80),
             height: min(680, visibleFrame.height - 80)),
      display: false
    )
    let savedFrame = seedWindow.frame
    seedWindow.saveFrame(usingName: autosaveName)

    let window = MainFlutterWindow(
      contentRect: NSRect(x: 0, y: 0, width: 800, height: 600),
      styleMask: styleMask,
      backing: .buffered,
      defer: false
    )

    XCTAssertTrue(
      window.configureMainWindowChromeAndRestoreFrame(
        autosaveName: autosaveName
      )
    )
    XCTAssertTrue(window.styleMask.contains(.fullSizeContentView))
    XCTAssertFalse(window.isMovable)
    XCTAssertEqual(window.frame.origin.x, savedFrame.origin.x, accuracy: 0.01)
    XCTAssertEqual(window.frame.origin.y, savedFrame.origin.y, accuracy: 0.01)
    XCTAssertEqual(window.frame.width, savedFrame.width, accuracy: 0.01)
    XCTAssertEqual(window.frame.height, savedFrame.height, accuracy: 0.01)

    let firstRestoredFrame = window.frame
    XCTAssertTrue(
      window.configureMainWindowChromeAndRestoreFrame(
        autosaveName: autosaveName
      )
    )
    XCTAssertEqual(window.frame, firstRestoredFrame)
    _ = window.setFrameAutosaveName("")
    XCTAssertEqual(window.frameAutosaveName, "")
  }

  func testNotificationAuthorizationFailureUsesExpectedErrorCode() {
    let window = MainFlutterWindow()

    let error = window.notificationAuthorizationFailedError(
      message: "Notifications are disabled for Trail in System Settings."
    )

    XCTAssertEqual(error.code, "notification_authorization_failed")
    XCTAssertEqual(
      error.message,
      "Notifications are disabled for Trail in System Settings."
    )
    XCTAssertNil(error.details)
  }

  func testItermClipboardSelectionsMapToNamedPasteboards() {
    XCTAssertEqual(
      MainFlutterWindow.itermClipboardPasteboardName(for: "c"),
      NSPasteboard.Name.general
    )
    XCTAssertEqual(
      MainFlutterWindow.itermClipboardPasteboardName(for: "find"),
      NSPasteboard.Name.find
    )
    XCTAssertEqual(
      MainFlutterWindow.itermClipboardPasteboardName(for: "font"),
      NSPasteboard.Name.font
    )
    XCTAssertEqual(
      MainFlutterWindow.itermClipboardPasteboardName(for: "unknown"),
      NSPasteboard.Name.general
    )
  }

  func testPreferredForegroundWindowChoosesFlutterWindowFirst() {
    let utilityWindow = NSWindow()
    let mainWindow = MainFlutterWindow()

    let selected = AppDelegate.preferredForegroundWindow(
      from: [utilityWindow, mainWindow]
    )

    XCTAssertTrue(selected === mainWindow)
  }

  func testPreferredForegroundWindowFallsBackToKeyCapableWindow() {
    let keyCapableWindow = NSWindow()

    let selected = AppDelegate.preferredForegroundWindow(
      from: [keyCapableWindow]
    )

    XCTAssertTrue(selected === keyCapableWindow)
  }

  func testActivationPrioritizesQuitConfirmationOverTerminal() {
    let mainWindow = MainFlutterWindow()
    let confirmation = NSAlert().window
    let selected = AppDelegate.preferredActivationWindow(
      from: [mainWindow, confirmation], modalWindow: confirmation, keyWindow: mainWindow
    )
    XCTAssertTrue(selected === confirmation)
    // Shutdown must still find Flutter, even with a native dialog present.
    XCTAssertTrue(
      AppDelegate.preferredForegroundWindow(from: [confirmation, mainWindow]) === mainWindow
    )
  }

  func testActivationPreservesVisibleUpdateWindow() {
    let mainWindow = MainFlutterWindow()
    let updateWindow = NSWindow(
      contentRect: NSRect(x: 100, y: 100, width: 400, height: 200),
      styleMask: [.titled, .closable], backing: .buffered, defer: false
    )
    updateWindow.orderFront(nil)
    defer { updateWindow.orderOut(nil) }
    let selected = AppDelegate.preferredActivationWindow(
      from: [mainWindow, updateWindow], modalWindow: nil, keyWindow: updateWindow
    )
    XCTAssertTrue(selected === updateWindow)
  }

  func testActivationFallsBackToTerminalWhenUtilityWindowIsHidden() {
    let mainWindow = MainFlutterWindow()
    let hiddenWindow = NSWindow()
    let selected = AppDelegate.preferredActivationWindow(
      from: [hiddenWindow, mainWindow], modalWindow: nil, keyWindow: hiddenWindow
    )
    XCTAssertTrue(selected === mainWindow)
  }

  func testNativeWindowDragRegionCoversTitlebarExceptTrailingControls() {
    let contentSize = NSSize(width: 900, height: 600)

    XCTAssertTrue(
      MainFlutterWindow.shouldStartNativeWindowDrag(
        at: NSPoint(x: 80, y: 580),
        contentSize: contentSize
      )
    )
    XCTAssertTrue(
      MainFlutterWindow.shouldStartNativeWindowDrag(
        at: NSPoint(x: 450, y: 580),
        contentSize: contentSize
      )
    )
    for x in [860.0, 874.0, 888.0] {
      XCTAssertFalse(
        MainFlutterWindow.shouldStartNativeWindowDrag(
          at: NSPoint(x: x, y: 580),
          contentSize: contentSize
        ),
        "Toolbar controls must receive clicks instead of dragging the window"
      )
    }
    XCTAssertFalse(
      MainFlutterWindow.shouldStartNativeWindowDrag(
        at: NSPoint(x: 880, y: 580),
        contentSize: contentSize
      )
    )
    XCTAssertFalse(
      MainFlutterWindow.shouldStartNativeWindowDrag(
        at: NSPoint(x: 80, y: 530),
        contentSize: contentSize
      )
    )
  }

  func testMeasuredUnifiedChromeGapsExcludeTabsControlsAndTrafficLights() {
    let size = NSSize(width: 900, height: 600)
    let screen = NSRect(x: -1200, y: 200, width: 900, height: 600)
    let gaps = [NSRect(x: 0, y: 0, width: 90, height: 54),
                NSRect(x: 430, y: 4, width: 200, height: 46)]
    for (x, expected) in [(80.0, true), (104.0, false), (200.0, false),
                          (440.0, true), (640.0, false), (874.0, false)] {
      XCTAssertEqual(MainFlutterWindow.shouldStartNativeWindowDrag(
        at: NSPoint(x: x, y: 578), contentSize: size,
        chromeHeight: 54, draggableRegions: gaps), expected)
      XCTAssertEqual(MainFlutterWindow.shouldStartNativeWindowDrag(
        atMouseLocation: NSPoint(x: screen.minX + x, y: 778), windowFrame: screen,
        chromeHeight: 54, draggableRegions: gaps), expected)
    }
    XCTAssertFalse(MainFlutterWindow.shouldStartNativeWindowDrag(
      at: NSPoint(x: 22, y: 577), contentSize: size,
      standardButtonFrames: [NSRect(x: 16, y: 570, width: 14, height: 14)],
      chromeHeight: 54, draggableRegions: gaps))
    XCTAssertFalse(MainFlutterWindow.shouldStartNativeWindowDrag(
      at: NSPoint(x: 440, y: 540), contentSize: size,
      chromeHeight: 54, draggableRegions: gaps))
    XCTAssertFalse(MainFlutterWindow.shouldStartNativeWindowDrag(
      at: NSPoint(x: 440, y: 578), contentSize: size,
      chromeHeight: 54, draggableRegions: []),
      "An unmeasured or resized layout must not hijack controls")
  }

  func testPerimeterStripsAboveAndBelowTabsDragWindowWhileTabCenterDoesNot() {
    let size = NSSize(width: 900, height: 600)
    // 46pt bar = 9pt top perimeter + 28pt tab band + 9pt bottom perimeter.
    let regions = [
      NSRect(x: 0, y: 0, width: 90, height: 46),
      NSRect(x: 90, y: 0, width: 650, height: 9),
      NSRect(x: 90, y: 37, width: 650, height: 9),
    ]
    // Top perimeter above tab (yFromTop = 4 -> y = 596).
    XCTAssertTrue(MainFlutterWindow.shouldStartNativeWindowDrag(
      at: NSPoint(x: 240, y: 596), contentSize: size,
      chromeHeight: 46, draggableRegions: regions))
    // Bottom perimeter below tab (yFromTop = 42 -> y = 558).
    XCTAssertTrue(MainFlutterWindow.shouldStartNativeWindowDrag(
      at: NSPoint(x: 240, y: 558), contentSize: size,
      chromeHeight: 46, draggableRegions: regions))
    // Tab body center (yFromTop = 23 -> y = 577) belongs to Flutter tab drag.
    XCTAssertFalse(MainFlutterWindow.shouldStartNativeWindowDrag(
      at: NSPoint(x: 240, y: 577), contentSize: size,
      chromeHeight: 46, draggableRegions: regions))
  }

  func testTrafficLightsStayCenteredDuringNativeTitleLayout() throws {
    let window = MainFlutterWindow(
      contentRect: NSRect(x: 100, y: 200, width: 900, height: 600),
      styleMask: [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView],
      backing: .buffered, defer: false)
    window.isReleasedWhenClosed = false
    window.titleVisibility = .hidden
    window.titlebarAppearsTransparent = true
    window.orderFront(nil)
    defer { window.orderOut(nil) }
    for height: CGFloat in [44, 54, 44] {
      window.setFrame(window.frame.insetBy(dx: -10, dy: -10), display: false)
      window.updateTitleBarLayout(sidebarWidth: nil, height: height, draggableRegions: [])
      for title in ["⠋ | ianvs-terminal", "⠙ | ianvs-terminal", "中文对话 | ianvs-terminal"] {
        func assertCentered(_ phase: String) throws {
          for type: NSWindow.ButtonType in [.closeButton, .miniaturizeButton, .zoomButton] {
            let button = try XCTUnwrap(window.standardWindowButton(type))
            let rect = button.convert(button.bounds, to: nil)
            XCTAssertEqual(window.frame.height - rect.midY, height / 2, accuracy: 0.5,
              "Title \(title), button \(type.rawValue), \(phase): must stay centered")
          }
        }
        window.title = title
        // A later update() used to conceal the green button's intermediate jump.
        try assertCentered("immediately after title")
        window.contentView?.superview?.layoutSubtreeIfNeeded()
        try assertCentered("after native layout")
        window.update()
        try assertCentered("after window update")
      }
    }
  }

  func testMeasuredUnifiedChromeUsesNativeMouseDownAndRevokesOldResizeRegions() throws {
    let window = DragTrackingMainFlutterWindow(
      contentRect: NSRect(x: 0, y: 0, width: 800, height: 600),
      styleMask: [.titled, .closable, .miniaturizable, .resizable],
      backing: .buffered, defer: false)
    window.styleMask.insert(.fullSizeContentView)
    window.setFrame(NSRect(x: 100, y: 200, width: 800, height: 600), display: false)
    window.updateTitleBarLayout(sidebarWidth: nil, height: 54,
      draggableRegions: [NSRect(x: 400, y: 4, width: 100, height: 46)])
    func mouseDown(_ x: CGFloat) throws -> NSEvent {
      try XCTUnwrap(NSEvent.mouseEvent(
        with: .leftMouseDown, location: NSPoint(x: x, y: 578),
        modifierFlags: [], timestamp: 1, windowNumber: window.windowNumber,
        context: nil, eventNumber: 1, clickCount: 1, pressure: 1))
    }
    XCTAssertFalse(window.performNativeWindowDragIfNeeded(for: try mouseDown(200)))
    let original = try mouseDown(450)
    XCTAssertTrue(window.performNativeWindowDragIfNeeded(for: original))
    XCTAssertTrue(window.performedDragEvent === original)
    window.setFrame(NSRect(x: 100, y: 200, width: 900, height: 600), display: false)
    XCTAssertFalse(window.performNativeWindowDragIfNeeded(for: try mouseDown(450)))
    window.updateTitleBarLayout(sidebarWidth: nil, height: 54,
      draggableRegions: [NSRect(x: 500, y: 4, width: 100, height: 46)])
    XCTAssertTrue(window.performNativeWindowDragIfNeeded(for: try mouseDown(550)))
  }

  func testChromeControlsReceiveNativeClickAndDragSequence() throws {
    let window = DragTrackingMainFlutterWindow(
      contentRect: NSRect(x: 0, y: 0, width: 800, height: 600),
      styleMask: [.titled, .closable, .resizable, .fullSizeContentView],
      backing: .buffered, defer: false)
    let controller = ChromeMouseTrackingController()
    controller.view = NSView(frame: NSRect(x: 0, y: 0, width: 800, height: 600))
    window.contentViewController = controller
    window.setFrame(NSRect(x: 100, y: 200, width: 800, height: 600), display: false)
    window.updateTitleBarLayout(sidebarWidth: nil, height: 44,
      draggableRegions: [NSRect(x: 400, y: 0, width: 200, height: 44)])
    func event(_ type: NSEvent.EventType, _ x: CGFloat, _ y: CGFloat) throws -> NSEvent {
      try XCTUnwrap(NSEvent.mouseEvent(with: type, location: NSPoint(x: x, y: y),
        modifierFlags: [], timestamp: 1, windowNumber: window.windowNumber,
        context: nil, eventNumber: 1, clickCount: 1, pressure: 1))
    }
    // A tab and the right AI action both receive an actual window event pair.
    for x: CGFloat in [200, 740] {
      let down = try event(.leftMouseDown, x, 578)
      let up = try event(.leftMouseUp, x, 578)
      window.sendEvent(down)
      window.sendEvent(up)
      XCTAssertTrue(controller.received.suffix(2).first === down)
      XCTAssertTrue(controller.received.last === up)
    }
    let down = try event(.leftMouseDown, 200, 578)
    let drag = try event(.leftMouseDragged, 450, 578)
    let up = try event(.leftMouseUp, 300, 400)
    let initialFrame = window.frame
    window.sendEvent(down)
    XCTAssertFalse(window.isMovable)
    window.sendEvent(drag)
    XCTAssertFalse(window.isMovable)
    XCTAssertNil(window.performedDragEvent)
    window.sendEvent(up)
    XCTAssertTrue(window.isMovable)
    XCTAssertEqual(window.frame, initialFrame)
    XCTAssertTrue(controller.received.suffix(3).first === down)
    XCTAssertTrue(controller.received.suffix(2).first === drag)
    XCTAssertTrue(controller.received.last === up)
    XCTAssertFalse(window.forwardChromeMouseEvent(up), "Release clears the captured responder")
    XCTAssertFalse(window.forwardChromeMouseEvent(try event(.leftMouseDown, 200, 300)))
    XCTAssertFalse(window.forwardChromeMouseEvent(try event(.rightMouseDown, 200, 578)))
    let gap = try event(.leftMouseDown, 450, 578)
    XCTAssertFalse(window.forwardChromeMouseEvent(gap))
    window.isMovable = false
    window.sendEvent(gap)
    XCTAssertTrue(window.performedDragEvent === gap)
    XCTAssertEqual(window.movableDuringPerformDrag, true)
    XCTAssertFalse(window.isMovable)
    if let close = window.standardWindowButton(.closeButton) {
      let point = close.convert(NSPoint(x: close.bounds.midX, y: close.bounds.midY), to: nil)
      XCTAssertFalse(window.forwardChromeMouseEvent(try event(.leftMouseDown, point.x, point.y)))
    }
  }

  func testTransparentTitlebarStillDeliversTabDragToFlutter() throws {
    let window = DragTrackingMainFlutterWindow(
      contentRect: NSRect(x: 0, y: 0, width: 800, height: 600),
      styleMask: [.titled, .closable, .resizable, .fullSizeContentView],
      backing: .buffered, defer: false)
    let controller = ChromeMouseTrackingController()
    controller.view = TransparentChromeView(frame: NSRect(x: 0, y: 0, width: 800, height: 600))
    window.contentViewController = controller
    window.updateTitleBarLayout(sidebarWidth: nil, height: 54,
      draggableRegions: [NSRect(x: 500, y: 0, width: 200, height: 54)])
    let events = try [NSEvent.EventType.leftMouseDown, .leftMouseDragged, .leftMouseUp]
      .enumerated().map { index, type in
        try XCTUnwrap(NSEvent.mouseEvent(with: type,
          location: NSPoint(x: 200 + index * 50, y: Int(window.frame.height) - 22),
          modifierFlags: [], timestamp: Double(index), windowNumber: window.windowNumber,
          context: nil, eventNumber: index, clickCount: 1, pressure: 1))
      }
    for event in events {
      XCTAssertTrue(window.forwardChromeMouseEvent(event),
        "Transparent native titlebar hit-testing must not steal a tab drag")
    }
    XCTAssertEqual(controller.received.count, 3)
    XCTAssertNil(window.performedDragEvent)
  }

  func testTerminationWarningIncludesRetainedUnknownAndUnreviewedWork() {
    let warning = AppDelegate.terminationConsequences
    if Locale.preferredLanguages.first?.hasPrefix("zh") == true {
      for fact in ["草稿", "未审", "未知", "远端命令", "取消"] {
        XCTAssertTrue(warning.contains(fact))
      }
    } else {
      for fact in ["drafts", "unreviewed", "unknown", "Remote commands", "Cancel"] {
        XCTAssertTrue(warning.contains(fact))
      }
    }
  }

  func testSidebarControlReceivesMouseClicksInBothCoordinateSpaces() {
    for x in [90.0, 104.0, 117.0] {
      XCTAssertFalse(
        MainFlutterWindow.shouldStartNativeWindowDrag(
          at: NSPoint(x: x, y: 580),
          contentSize: NSSize(width: 900, height: 600)
        )
      )
      XCTAssertFalse(
        MainFlutterWindow.shouldStartNativeWindowDrag(
          atMouseLocation: NSPoint(x: 100 + x, y: 780),
          windowFrame: NSRect(x: 100, y: 200, width: 900, height: 600)
        )
      )
    }
  }

  func testSidebarHeaderControlsFollowResizedWidth() {
    let size = NSSize(width: 1200, height: 700)
    let frame = NSRect(x: 100, y: 200, width: size.width, height: size.height)
    for width in [240.0, 280.0, 480.0] {
      for x in [104.0, width - 26, width - 4] {
        XCTAssertFalse(MainFlutterWindow.shouldStartNativeWindowDrag(
          at: NSPoint(x: x, y: 678), contentSize: size, sidebarWidth: width
        ))
        XCTAssertFalse(MainFlutterWindow.shouldStartNativeWindowDrag(
          atMouseLocation: NSPoint(x: 100 + x, y: 878), windowFrame: frame,
          sidebarWidth: width
        ))
      }
      for x in [170.0, width + 40, 1174.0] {
        XCTAssertTrue(MainFlutterWindow.shouldStartNativeWindowDrag(
          at: NSPoint(x: x, y: 678), contentSize: size, sidebarWidth: width
        ))
      }
      XCTAssertTrue(MainFlutterWindow.shouldStartNativeWindowDrag(
        at: NSPoint(x: width - 26, y: 678), contentSize: size
      ), "The old sidebar gear position becomes draggable in top-tabs mode")
    }
  }

  func testNativeWindowDragRegionAvoidsStandardWindowButtons() {
    let contentSize = NSSize(width: 900, height: 600)
    let closeButtonFrame = NSRect(x: 16, y: 570, width: 14, height: 14)

    XCTAssertFalse(
      MainFlutterWindow.shouldStartNativeWindowDrag(
        at: NSPoint(x: 22, y: 577),
        contentSize: contentSize,
        standardButtonFrames: [closeButtonFrame]
      )
    )
    XCTAssertTrue(
      MainFlutterWindow.shouldStartNativeWindowDrag(
        at: NSPoint(x: 80, y: 577),
        contentSize: contentSize,
        standardButtonFrames: [closeButtonFrame]
      )
    )
  }

  func testNativeWindowDragRegionMatchesScreenCoordinates() {
    let windowFrame = NSRect(x: 100, y: 200, width: 800, height: 600)

    XCTAssertTrue(
      MainFlutterWindow.shouldStartNativeWindowDrag(
        atMouseLocation: NSPoint(x: 250, y: 778),
        windowFrame: windowFrame
      )
    )
    XCTAssertTrue(
      MainFlutterWindow.shouldStartNativeWindowDrag(
        atMouseLocation: NSPoint(x: 500, y: 778),
        windowFrame: windowFrame
      )
    )
    XCTAssertFalse(
      MainFlutterWindow.shouldStartNativeWindowDrag(
        atMouseLocation: NSPoint(x: 870, y: 778),
        windowFrame: windowFrame
      )
    )
    XCTAssertFalse(
      MainFlutterWindow.shouldStartNativeWindowDrag(
        atMouseLocation: NSPoint(x: 190, y: 730),
        windowFrame: windowFrame
      )
    )
  }

  func testNativeWindowDragRegionAvoidsStandardWindowButtonsInScreenCoordinates() {
    let windowFrame = NSRect(x: 100, y: 200, width: 800, height: 600)
    let closeButtonFrame = NSRect(x: 116, y: 770, width: 14, height: 14)

    XCTAssertFalse(
      MainFlutterWindow.shouldStartNativeWindowDrag(
        atMouseLocation: NSPoint(x: 122, y: 777),
        windowFrame: windowFrame,
        standardButtonFrames: [closeButtonFrame]
      )
    )
    XCTAssertTrue(
      MainFlutterWindow.shouldStartNativeWindowDrag(
        atMouseLocation: NSPoint(x: 250, y: 777),
        windowFrame: windowFrame,
        standardButtonFrames: [closeButtonFrame]
      )
    )
  }

  func testNativeWindowDragUsesOriginalMouseDownEventSynchronously() throws {
    let window = DragTrackingMainFlutterWindow(
      contentRect: NSRect(x: 0, y: 0, width: 800, height: 600),
      styleMask: [.titled, .closable, .miniaturizable, .resizable],
      backing: .buffered,
      defer: false
    )
    window.styleMask.insert(.fullSizeContentView)
    window.setFrame(
      NSRect(x: 100, y: 200, width: 800, height: 600),
      display: false
    )
    window.updateTitleBarLayout(sidebarWidth: nil, height: 44,
      draggableRegions: [NSRect(x: 300, y: 0, width: 200, height: 44)])
    let mouseDown = try XCTUnwrap(
      NSEvent.mouseEvent(
        with: .leftMouseDown,
        location: NSPoint(x: 400, y: 580),
        modifierFlags: [],
        timestamp: 1,
        windowNumber: window.windowNumber,
        context: nil,
        eventNumber: 1,
        clickCount: 1,
        pressure: 1
      )
    )

    XCTAssertTrue(window.performNativeWindowDragIfNeeded(for: mouseDown))
    XCTAssertTrue(window.performedDragEvent === mouseDown)
  }

  func testOsc72PasteboardAndOperationMappingsAreDeterministic() {
    XCTAssertEqual(
      MainFlutterWindow.osc72PasteboardTypes(for: "text/plain"),
      [.string]
    )
    XCTAssertEqual(
      MainFlutterWindow.osc72PasteboardTypes(for: "text/uri-list"),
      [.fileURL, .URL]
    )
    XCTAssertEqual(MainFlutterWindow.osc72OperationMask([.copy, .move]), 3)
    XCTAssertEqual(MainFlutterWindow.osc72OperationMask(.copy), 1)
    XCTAssertEqual(MainFlutterWindow.osc72OperationMask([]), 0)
  }

  func testUserAttentionMappingsAcceptOnlyOwnedModes() {
    XCTAssertEqual(
      MainFlutterWindow.userAttentionType(for: "critical"),
      .criticalRequest
    )
    XCTAssertEqual(
      MainFlutterWindow.userAttentionType(for: "informational"),
      .informationalRequest
    )
    XCTAssertNil(MainFlutterWindow.userAttentionType(for: "yes"))
    XCTAssertNil(MainFlutterWindow.userAttentionType(for: "critical "))
  }

  func testOsc72UriListAndBoundedReadRange() throws {
    let data = try XCTUnwrap(
      MainFlutterWindow.osc72UriListData([
        URL(fileURLWithPath: "/tmp/a b.txt"),
        URL(fileURLWithPath: "/tmp/c.txt")
      ])
    )
    XCTAssertEqual(
      String(data: data, encoding: .utf8),
      "file:///tmp/a%20b.txt\r\nfile:///tmp/c.txt\r\n"
    )
    XCTAssertEqual(
      MainFlutterWindow.osc72ReadRange(offset: 3072, maxBytes: 3072, dataCount: 5000),
      3072..<5000
    )
    XCTAssertNil(
      MainFlutterWindow.osc72ReadRange(offset: 0, maxBytes: 4096, dataCount: 5000)
    )
    XCTAssertNil(
      MainFlutterWindow.osc72ReadRange(offset: 5001, maxBytes: 1, dataCount: 5000)
    )
  }

  func testOsc5522MimeMappingsPatternsAndPasteboardListingAreDeterministic() throws {
    XCTAssertEqual(MainFlutterWindow.pasteboardType(forMime: "text/plain"), .string)
    XCTAssertEqual(MainFlutterWindow.pasteboardType(forMime: "image/png"), .png)
    XCTAssertEqual(MainFlutterWindow.mime(forPasteboardType: .html), "text/html")
    let customType = MainFlutterWindow.pasteboardType(
      forMime: "application/x-ianvs-probe"
    )
    XCTAssertTrue(customType.rawValue.hasPrefix("dev.ianvs.terminal.mime."))
    XCTAssertEqual(
      MainFlutterWindow.mime(forPasteboardType: customType),
      "application/x-ianvs-probe"
    )
    XCTAssertTrue(MainFlutterWindow.mimePattern("image/*", matches: "image/png"))
    XCTAssertTrue(MainFlutterWindow.mimePattern("*/*", matches: "application/pdf"))
    XCTAssertFalse(MainFlutterWindow.mimePattern("text/*", matches: "image/png"))

    let pasteboard = NSPasteboard.withUniqueName()
    pasteboard.clearContents()
    XCTAssertTrue(pasteboard.setData(Data([0, 1, 2]), forType: .png))
    XCTAssertTrue(pasteboard.setData(Data("hello".utf8), forType: .string))
    XCTAssertEqual(
      MainFlutterWindow.clipboardMimeTypes(pasteboard),
      ["image/png", "image/tiff", "text/plain"]
    )
    pasteboard.releaseGlobally()

    let customPasteboard = NSPasteboard.withUniqueName()
    XCTAssertTrue(
      MainFlutterWindow.writeClipboardEntries(
        [
          (customType, Data([3, 2, 1])),
          (
            MainFlutterWindow.pasteboardType(
              forMime: "application/octet-stream"
            ),
            Data([3, 2, 1])
          ),
        ],
        to: customPasteboard
      )
    )
    XCTAssertEqual(
      MainFlutterWindow.clipboardMimeTypes(customPasteboard),
      ["application/octet-stream", "application/x-ianvs-probe"]
    )
    XCTAssertEqual(customPasteboard.data(forType: customType), Data([3, 2, 1]))
    customPasteboard.releaseGlobally()
  }

}
