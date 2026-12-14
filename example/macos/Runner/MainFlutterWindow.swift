import Cocoa
import AuthenticationServices
import FlutterMacOS
import UserNotifications

enum DartShutdownSafety: Equatable {
  enum UnsafeReason: Equatable {
    case channelUnavailable
    case invalidResponse
    case dartTimedOut
    case dartRejectedTermination
  }

  case safeToTerminate
  case unsafeToTerminate(UnsafeReason)

  static func fromPlatformResult(_ result: Any?) -> DartShutdownSafety {
    guard
      let message = result as? [AnyHashable: Any],
      let completed = message["completed"] as? Bool,
      let timedOut = message["timedOut"] as? Bool,
      let safeToTerminate = message["safeToTerminate"] as? Bool,
      let unsafeToTerminate = message["unsafeToTerminate"] as? Bool
    else {
      return .unsafeToTerminate(.invalidResponse)
    }
    if timedOut {
      return .unsafeToTerminate(.dartTimedOut)
    }
    guard completed, safeToTerminate, !unsafeToTerminate else {
      return .unsafeToTerminate(.dartRejectedTermination)
    }
    return .safeToTerminate
  }
}

class MainFlutterWindow: NSWindow, NSWindowDelegate, ASWebAuthenticationPresentationContextProviding {
  private var appleAuthenticationSession: ASWebAuthenticationSession?
  private var appleAuthenticationResult: FlutterResult?

  func presentationAnchor(for session: ASWebAuthenticationSession) -> ASPresentationAnchor {
    return self
  }

  private func finishAppleAuthentication(_ value: Any?) {
    let reply = appleAuthenticationResult
    appleAuthenticationResult = nil
    appleAuthenticationSession = nil
    reply?(value)
  }

  private func beginAppleAuthentication(_ arguments: Any?, result: @escaping FlutterResult) {
    guard appleAuthenticationSession == nil else {
      result(FlutterError(code: "oauth_busy", message: "Authentication is already running", details: nil))
      return
    }
    guard let args = arguments as? [String: Any], let raw = args["url"] as? String,
      let url = URL(string: raw), url.scheme == "https", url.host == "appleid.apple.com",
      url.path == "/auth/authorize", url.user == nil, url.password == nil,
      let state = args["state"] as? String, state.count == 43
    else {
      result(FlutterError(code: "oauth_invalid_url", message: "Invalid Apple authorization request", details: nil))
      return
    }
    appleAuthenticationResult = result
    let session = ASWebAuthenticationSession(url: url, callbackURLScheme: "work.ianvs.trail.auth") { [weak self] callback, error in
      DispatchQueue.main.async {
        guard let self = self, self.appleAuthenticationResult != nil else { return }
        if let error = error as? ASWebAuthenticationSessionError, error.code == .canceledLogin {
          self.finishAppleAuthentication(FlutterError(code: "oauth_cancelled", message: "Authentication cancelled", details: nil))
          return
        }
        guard error == nil, let callback = callback,
          callback.scheme == "work.ianvs.trail.auth", callback.host == "apple",
          let components = URLComponents(url: callback, resolvingAgainstBaseURL: false),
          components.queryItems?.filter({ $0.name == "state" }).map({ $0.value }) == [state]
        else {
          self.finishAppleAuthentication(FlutterError(code: "oauth_failed", message: "Apple authentication failed", details: nil))
          return
        }
        self.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
        self.finishAppleAuthentication(callback.absoluteString)
      }
    }
    session.presentationContextProvider = self
    appleAuthenticationSession = session
    if !session.start() {
      finishAppleAuthentication(FlutterError(code: "oauth_unavailable", message: "Cannot start system authentication", details: nil))
    }
  }
  private struct Osc72DropTarget {
    let sessionId: String
    let mimeTypes: [String]
  }

  private struct Osc72DropPayload {
    let mimeTypes: [String]
    let dataByMimeType: [String: Data]
  }

  private static let chromeBarHeight: CGFloat = 46
  // Matches Flutter's 90 pt inset, 28 pt buttons and 12 pt trailing padding.
  private static let sidebarControlRange: ClosedRange<CGFloat> = 90...118
  private static let maxOsc72DropBytes = 64 * 1024 * 1024
  private static let mimePasteboardTypePrefix = "dev.ianvs.terminal.mime."
  static let mainWindowFrameAutosaveName = "IanvsTerminalMainWindow"

  private var windowBridgeChannel: FlutterMethodChannel?
  private var shutdownChannel: FlutterMethodChannel?
  private var sidebarChromeWidth: CGFloat?
  private var configuredChromeHeight: CGFloat = 46
  private var chromeDragRegions: [NSRect]? = []
  private var trafficLightLayoutObservers: [NSObjectProtocol] = []
  private var observedTrafficLightViews: [NSView] = []
  private var isCenteringTrafficLights = false
  private var notificationExpiryWorkItems: [String: DispatchWorkItem] = [:]
  private var attentionRequestIds: Set<Int> = []
  private var osc72DropTarget: Osc72DropTarget?
  private var osc72DropPayloads: [String: Osc72DropPayload] = [:]
  private var osc72DropDecision: NSDragOperation = []

  private static func isTitleBarControl(
    x: CGFloat,
    windowWidth: CGFloat,
    sidebarWidth: CGFloat?
  ) -> Bool {
    let headerWidth = min(sidebarWidth ?? windowWidth, windowWidth)
    let commandRange = (headerWidth - 40)...(headerWidth - 12)
    // The divider is draggable over the title bar as well as the sidebar body.
    let onDivider = sidebarWidth != nil && x >= headerWidth - 8 && x <= headerWidth
    return sidebarControlRange.contains(x) || commandRange.contains(x) || onDivider
  }

  static func shouldStartNativeWindowDrag(
    at point: NSPoint,
    contentSize: NSSize,
    standardButtonFrames: [NSRect] = [],
    sidebarWidth: CGFloat? = nil,
    chromeHeight: CGFloat = 46,
    draggableRegions: [NSRect]? = nil
  ) -> Bool {
    guard contentSize.width > 0, contentSize.height > 0 else {
      return false
    }

    guard
      point.x >= 0,
      point.x <= contentSize.width,
      point.y >= contentSize.height - chromeHeight,
      point.y <= contentSize.height
    else {
      return false
    }

    let topPoint = NSPoint(x: point.x, y: contentSize.height - point.y)
    let draggable = draggableRegions.map { regions in
      regions.contains { $0.contains(topPoint) }
    } ?? !isTitleBarControl(x: point.x, windowWidth: contentSize.width,
                          sidebarWidth: sidebarWidth)
    return draggable && !standardButtonFrames.contains { $0.contains(point) }
  }

  static func shouldStartNativeWindowDrag(
    atMouseLocation mouseLocation: NSPoint,
    windowFrame: NSRect,
    standardButtonFrames: [NSRect] = [],
    sidebarWidth: CGFloat? = nil,
    chromeHeight: CGFloat = 46,
    draggableRegions: [NSRect]? = nil
  ) -> Bool {
    guard windowFrame.width > 0, windowFrame.height > 0 else {
      return false
    }

    let xFromLeft = mouseLocation.x - windowFrame.minX
    let yFromTop = windowFrame.maxY - mouseLocation.y
    guard
      xFromLeft >= 0,
      xFromLeft <= windowFrame.width,
      yFromTop >= 0,
      yFromTop <= chromeHeight
    else {
      return false
    }

    let topPoint = NSPoint(x: xFromLeft, y: yFromTop)
    let draggable = draggableRegions.map { regions in
      regions.contains { $0.contains(topPoint) }
    } ?? !isTitleBarControl(x: xFromLeft, windowWidth: windowFrame.width,
                          sidebarWidth: sidebarWidth)
    return draggable && !standardButtonFrames.contains { $0.contains(mouseLocation) }
  }

  static func pasteboardType(forMime mime: String) -> NSPasteboard.PasteboardType {
    switch mime.lowercased() {
    case "text/plain": return .string
    case "text/html": return .html
    case "text/rtf": return .rtf
    case "image/png": return .png
    case "image/tiff": return .tiff
    default:
      let encoded = mime.utf8.map { String(format: "%02x", $0) }.joined()
      return NSPasteboard.PasteboardType(mimePasteboardTypePrefix + encoded)
    }
  }

  static func mime(forPasteboardType type: NSPasteboard.PasteboardType) -> String {
    switch type {
    case .string: return "text/plain"
    case .html: return "text/html"
    case .rtf: return "text/rtf"
    case .png: return "image/png"
    case .tiff: return "image/tiff"
    default:
      if type.rawValue.hasPrefix(mimePasteboardTypePrefix) {
        let encoded = type.rawValue.dropFirst(mimePasteboardTypePrefix.count)
        guard encoded.count.isMultiple(of: 2) else { return type.rawValue.lowercased() }
        var bytes: [UInt8] = []
        bytes.reserveCapacity(encoded.count / 2)
        var index = encoded.startIndex
        while index < encoded.endIndex {
          let next = encoded.index(index, offsetBy: 2)
          guard let byte = UInt8(encoded[index..<next], radix: 16) else {
            return type.rawValue.lowercased()
          }
          bytes.append(byte)
          index = next
        }
        return String(bytes: bytes, encoding: .utf8) ?? type.rawValue.lowercased()
      }
      switch type.rawValue.lowercased() {
      case "nsstringpboardtype": return "text/plain"
      case "apple png pasteboard type": return "image/png"
      case "next tiff v4.0 pasteboard type": return "image/tiff"
      default: return type.rawValue.lowercased()
      }
    }
  }

  static func isMimeType(_ value: String) -> Bool {
    let parts = value.split(separator: "/", maxSplits: 1, omittingEmptySubsequences: false)
    return parts.count == 2 && parts.allSatisfy { !$0.isEmpty && $0.count <= 127 }
  }

  static func userAttentionType(
    for value: String
  ) -> NSApplication.RequestUserAttentionType? {
    switch value {
    case "critical": return .criticalRequest
    case "informational": return .informationalRequest
    default: return nil
    }
  }

  static func mimePattern(_ pattern: String, matches mime: String) -> Bool {
    if pattern == "*/*" { return true }
    let patternParts = pattern.split(separator: "/", maxSplits: 1).map(String.init)
    let mimeParts = mime.split(separator: "/", maxSplits: 1).map(String.init)
    guard patternParts.count == 2, mimeParts.count == 2 else { return pattern == mime }
    return (patternParts[0] == "*" || patternParts[0] == mimeParts[0])
      && (patternParts[1] == "*" || patternParts[1] == mimeParts[1])
  }

  func installWindowCloseConfirmationDelegate() {
    delegate = self
  }

  func windowShouldClose(_ sender: NSWindow) -> Bool {
    if shouldCloseWindowAfterConfirmation() {
      AppDelegate.suppressNextTerminateConfirmation = true
      requestApplicationTermination()
    }
    // Keep the Flutter engine alive while AppDelegate waits for Dart cleanup.
    // The application termination reply will close the window afterwards.
    return false
  }

  func shouldCloseWindowAfterConfirmation() -> Bool {
    AppDelegate.confirmApplicationTermination()
  }

  func requestApplicationTermination() {
    NSApp.terminate(nil)
  }

  func requestDartShutdown(completion: @escaping (DartShutdownSafety) -> Void) {
    guard let shutdownChannel else {
      completion(.unsafeToTerminate(.channelUnavailable))
      return
    }
    shutdownChannel.invokeMethod(
      "requestShutdown",
      arguments: nil,
      result: { result in completion(DartShutdownSafety.fromPlatformResult(result)) }
    )
  }

  @discardableResult
  func configureMainWindowChromeAndRestoreFrame(
    autosaveName: String = MainFlutterWindow.mainWindowFrameAutosaveName
  ) -> Bool {
    titleVisibility = .hidden
    titlebarAppearsTransparent = true
    // Keep AppKit/WindowServer from claiming the transparent titlebar (y 0..28)
    // as an out-of-process window drag region over Flutter tabs. Native window
    // dragging is enabled exclusively inside performNativeWindowDragIfNeeded.
    isMovable = false
    isMovableByWindowBackground = false
    styleMask.insert(.fullSizeContentView)
    contentMinSize = NSSize(width: 640, height: 400)
    collectionBehavior.insert(.fullScreenPrimary)

    let restored = setFrameUsingName(autosaveName)
    setFrameAutosaveName(autosaveName)
    return restored
  }

  override func awakeFromNib() {
    let flutterViewController = FlutterViewController()
    let windowFrame = self.frame
    self.contentViewController = flutterViewController
    self.setFrame(windowFrame, display: true)
    configureMainWindowChromeAndRestoreFrame()
    installWindowCloseConfirmationDelegate()
    observeTrafficLightLayoutChanges()

    RegisterGeneratedPlugins(registry: flutterViewController)
    windowBridgeChannel = FlutterMethodChannel(
      name: "app/window_bridge",
      binaryMessenger: flutterViewController.engine.binaryMessenger
    )
    shutdownChannel = FlutterMethodChannel(
      name: "app/shutdown",
      binaryMessenger: flutterViewController.engine.binaryMessenger
    )
    bindNativeEditingMenuItems()
    bindNativeSettingsMenuItem()
    bindNativeTerminalFolderMenuItem()
    bindNativeTerminalSessionMenuItems()
    windowBridgeChannel?.setMethodCallHandler { [weak self] call, result in
      guard let self else {
        result(
          FlutterError(
            code: "window_unavailable",
            message: "Main window is unavailable",
            details: nil
          )
        )
        return
      }

      switch call.method {
      case "appleWebAuthentication":
        self.beginAppleAuthentication(call.arguments, result: result)
      case "cancelAppleWebAuthentication":
        self.appleAuthenticationSession?.cancel()
        self.finishAppleAuthentication(FlutterError(code: "oauth_cancelled", message: "Authentication cancelled", details: nil))
        result(nil)
      case "setTitleBarLayout":
        guard let arguments = call.arguments as? [String: Any] else {
          result(FlutterMethodNotImplemented)
          return
        }
        let height = arguments["height"] as? Double ?? Double(Self.chromeBarHeight)
        guard height.isFinite, height >= 0 else {
          result(FlutterError(code: "invalid_height", message: "Invalid title bar height", details: nil))
          return
        }
        var regions: [NSRect]?
        if let rawRegions = arguments["draggableRegions"] as? [[String: Double]] {
          guard rawRegions.allSatisfy({ r in
            ["x", "y", "width", "height"].allSatisfy { r[$0]?.isFinite == true }
              && r["width"]! >= 0 && r["height"]! >= 0
          }) else {
            result(FlutterError(code: "invalid_regions", message: "Invalid drag regions", details: nil))
            return
          }
          regions = rawRegions.map { r in
            NSRect(x: r["x"]!, y: r["y"]!, width: r["width"]!, height: r["height"]!)
          }
        } else if arguments["draggableRegions"] != nil {
          result(FlutterError(code: "invalid_regions", message: "Invalid drag regions", details: nil))
          return
        }
        if let width = arguments["sidebarWidth"] as? Double {
          guard width.isFinite, width > 0 else {
            result(FlutterError(code: "invalid_width", message: "Invalid sidebar width", details: nil))
            return
          }
          self.sidebarChromeWidth = CGFloat(width)
        } else {
          self.sidebarChromeWidth = nil
        }
        self.updateTitleBarLayout(sidebarWidth: self.sidebarChromeWidth,
                                  height: CGFloat(height), draggableRegions: regions)
        result(nil)
      case "resizeBy":
        guard
          let arguments = call.arguments as? [String: Any],
          let widthDelta = arguments["widthDelta"] as? Double,
          let heightDelta = arguments["heightDelta"] as? Double
        else {
          result(FlutterMethodNotImplemented)
          return
        }

        var nextFrame = self.frame
        nextFrame.size.width += CGFloat(widthDelta)
        nextFrame.size.height += CGFloat(heightDelta)
        nextFrame.origin.y -= CGFloat(heightDelta)
        self.setFrame(nextFrame, display: true)
        result(nil)
      case "setTitle":
        guard
          let arguments = call.arguments as? [String: Any],
          let title = arguments["title"] as? String
        else {
          result(FlutterMethodNotImplemented)
          return
        }

        self.title = title
        result(nil)
      case "requestQuitConfirmation":
        NSApp.terminate(nil)
        result(nil)
      case "windowMetrics":
        var metrics: [String: Any] = [
          "frameWidth": Double(self.frame.size.width),
          "frameHeight": Double(self.frame.size.height),
          "devicePixelRatio": Double(self.backingScaleFactor)
        ]
        if let contentSize = self.contentView?.bounds.size {
          metrics["contentWidth"] = Double(contentSize.width)
          metrics["contentHeight"] = Double(contentSize.height)
        }
        result(metrics)
      case "openExternalUrl":
        guard
          let arguments = call.arguments as? [String: Any],
          let rawUrl = arguments["url"] as? String,
          let url = URL(string: rawUrl)
        else {
          result(
            FlutterError(
              code: "invalid_url",
              message: "External URL is missing or invalid",
              details: nil
            )
          )
          return
        }

        let allowedSchemes: Set<String> = ["http", "https", "file"]
        guard
          let scheme = url.scheme?.lowercased(),
          allowedSchemes.contains(scheme),
          (scheme == "file" ? !url.path.isEmpty : url.host != nil)
        else {
          result(
            FlutterError(
              code: "unsupported_url_scheme",
              message: "External URL scheme is not allowed",
              details: nil
            )
          )
          return
        }

        if !NSWorkspace.shared.open(url) {
          result(
            FlutterError(
              code: "open_failed",
              message: "macOS could not open the URL",
              details: rawUrl
            )
          )
          return
        }
        result(nil)
      case "requestUserAttention":
        self.requestUserAttention(arguments: call.arguments, result: result)
      case "cancelUserAttention":
        self.cancelUserAttention(arguments: call.arguments, result: result)
      case "chooseFileDownloadLocation":
        guard
          let arguments = call.arguments as? [String: Any],
          let rawName = arguments["suggestedName"] as? String
        else {
          result(FlutterMethodNotImplemented)
          return
        }
        let components = rawName.split(
          whereSeparator: { $0 == "/" || $0 == "\\" }
        )
        let candidate = String(components.last ?? "")
          .unicodeScalars
          .filter { !CharacterSet.controlCharacters.contains($0) }
          .prefix(160)
        let trimmed = String(String.UnicodeScalarView(candidate))
          .trimmingCharacters(in: .whitespacesAndNewlines)
        let safeName = trimmed.isEmpty || trimmed == "." || trimmed == ".."
          ? "Unnamed file"
          : trimmed
        let panel = NSSavePanel()
        panel.nameFieldStringValue = safeName
        panel.canCreateDirectories = true
        panel.isExtensionHidden = false
        panel.beginSheetModal(for: self) { response in
          result(response == .OK ? panel.url?.path : nil)
        }
      case "chooseTerminalFolder":
        let panel = NSOpenPanel()
        panel.title = "New Tab at Folder"
        panel.prompt = "Open"
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.allowsMultipleSelection = false
        panel.canCreateDirectories = true
        panel.resolvesAliases = true
        panel.beginSheetModal(for: self) { response in
          result(response == .OK ? panel.url?.path : nil)
        }
      case "chooseZmodemReceiveDirectory":
        let panel = NSOpenPanel()
        panel.title = "Receive ZMODEM Files"
        panel.message = "Choose a folder for files offered by the remote host."
        panel.prompt = "Receive Here"
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.allowsMultipleSelection = false
        panel.canCreateDirectories = true
        panel.resolvesAliases = true
        panel.beginSheetModal(for: self) { response in
          result(response == .OK ? panel.url?.path : nil)
        }
      case "chooseZmodemSendFiles":
        let panel = NSOpenPanel()
        panel.title = "Send Files with ZMODEM"
        panel.message = "Choose files to send to the remote host."
        panel.prompt = "Send"
        panel.canChooseFiles = true
        panel.canChooseDirectories = false
        panel.allowsMultipleSelection = true
        panel.resolvesAliases = true
        panel.beginSheetModal(for: self) { response in
          result(response == .OK ? panel.urls.map(\.path) : nil)
        }
      case "chooseRecordingFile":
        let panel = NSOpenPanel()
        panel.title = "Open Terminal Recording"
        panel.prompt = "Open"
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.allowsMultipleSelection = false
        panel.resolvesAliases = true
        if
          let arguments = call.arguments as? [String: Any],
          let rawInitialDirectory = arguments["initialDirectory"] as? String
        {
          let initialDirectory = rawInitialDirectory.trimmingCharacters(
            in: .whitespacesAndNewlines
          )
          var isDirectory: ObjCBool = false
          if
            !initialDirectory.isEmpty,
            FileManager.default.fileExists(
              atPath: initialDirectory,
              isDirectory: &isDirectory
            ),
            isDirectory.boolValue
          {
            panel.directoryURL = URL(
              fileURLWithPath: initialDirectory,
              isDirectory: true
            )
          }
        }
        panel.beginSheetModal(for: self) { response in
          result(response == .OK ? panel.url?.path : nil)
        }
      case "revealInFinder":
        guard
          let arguments = call.arguments as? [String: Any],
          let rawPath = arguments["path"] as? String
        else {
          result(FlutterMethodNotImplemented)
          return
        }
        let isBlank = rawPath
          .trimmingCharacters(in: .whitespacesAndNewlines)
          .isEmpty
        guard !isBlank, FileManager.default.fileExists(atPath: rawPath) else {
          result(
            FlutterError(
              code: "recording_path_missing",
              message: "The recording file does not exist",
              details: rawPath
            )
          )
          return
        }
        NSWorkspace.shared.activateFileViewerSelecting([
          URL(fileURLWithPath: rawPath).standardizedFileURL
        ])
        result(nil)
      case "movePathToTrash":
        guard
          let arguments = call.arguments as? [String: Any],
          let rawPath = arguments["path"] as? String
        else {
          result(FlutterMethodNotImplemented)
          return
        }
        let isBlank = rawPath
          .trimmingCharacters(in: .whitespacesAndNewlines)
          .isEmpty
        let url = URL(fileURLWithPath: rawPath).standardizedFileURL
        guard !isBlank, FileManager.default.fileExists(atPath: url.path) else {
          result(
            FlutterError(
              code: "recording_path_missing",
              message: "The recording file does not exist",
              details: rawPath
            )
          )
          return
        }
        do {
          var resultingURL: NSURL?
          try FileManager.default.trashItem(
            at: url,
            resultingItemURL: &resultingURL
          )
          result(true)
        } catch {
          result(
            FlutterError(
              code: "recording_trash_failed",
              message: "The recording could not be moved to Trash",
              details: error.localizedDescription
            )
          )
        }
      case "showNotification":
        self.showNotification(arguments: call.arguments, result: result)
      case "closeNotification":
        self.closeNotification(arguments: call.arguments, result: result)
      case "configureOsc72DropTarget":
        self.configureOsc72DropTarget(arguments: call.arguments, result: result)
      case "setOsc72DropDecision":
        self.setOsc72DropDecision(arguments: call.arguments, result: result)
      case "readOsc72DropData":
        self.readOsc72DropData(arguments: call.arguments, result: result)
      case "releaseOsc72Drop":
        self.releaseOsc72Drop(arguments: call.arguments, result: result)
      case "osc72DropTargetStatus":
        result([
          "enabled": self.osc72DropTarget != nil,
          "sessionId": (self.osc72DropTarget?.sessionId as Any?) ?? NSNull(),
          "mimeTypes": self.osc72DropTarget?.mimeTypes ?? [],
          "decision": Self.osc72OperationMask(self.osc72DropDecision),
          "cachedDrops": self.osc72DropPayloads.count
        ])
      case "writeClipboardMime":
        self.writeClipboardMime(arguments: call.arguments, result: result)
      case "writeClipboardText":
        self.writeClipboardText(arguments: call.arguments, result: result)
      case "readClipboardMime":
        self.readClipboardMime(arguments: call.arguments, result: result)
      case "listClipboardMimeTypes":
        result(Self.clipboardMimeTypes(NSPasteboard.general))
      default:
        result(FlutterMethodNotImplemented)
      }
    }

    super.awakeFromNib()
    centerTrafficLightButtonsInChromeBar()
  }

  deinit {
    for observer in trafficLightLayoutObservers {
      NotificationCenter.default.removeObserver(observer)
    }
    for workItem in notificationExpiryWorkItems.values {
      workItem.cancel()
    }
    notificationExpiryWorkItems.removeAll()
    for requestId in attentionRequestIds {
      NSApp.cancelUserAttentionRequest(requestId)
    }
    attentionRequestIds.removeAll()
    osc72DropPayloads.removeAll()
    NotificationCenter.default.removeObserver(self)
  }

  override func setFrame(_ frameRect: NSRect, display flag: Bool) {
    if frameRect.size != frame.size && chromeDragRegions != nil {
      // Fail closed until Flutter reports the resized controls' actual layout.
      chromeDragRegions = []
    }
    super.setFrame(frameRect, display: flag)
    centerTrafficLightButtonsInChromeBar()
  }

  func updateTitleBarLayout(sidebarWidth: CGFloat?, height: CGFloat,
                           draggableRegions: [NSRect]?) {
    let heightChanged = configuredChromeHeight != height
    sidebarChromeWidth = sidebarWidth
    configuredChromeHeight = height
    chromeDragRegions = draggableRegions ?? []
    if heightChanged || trafficLightLayoutObservers.isEmpty {
      centerTrafficLightButtonsInChromeBar()
    }
  }

  private var chromeMouseResponder: NSResponder?
  private var movableBeforeChromeGesture: Bool?

  private func endChromeMouseGesture() {
    chromeMouseResponder = nil
    if let movable = movableBeforeChromeGesture {
      isMovable = movable
      movableBeforeChromeGesture = nil
    }
  }

  override func resignKey() {
    endChromeMouseGesture()
    super.resignKey()
  }

  override func sendEvent(_ event: NSEvent) {
    if event.type == .leftMouseDown {
      // Recover if AppKit cancelled the preceding sequence without a mouse-up.
      endChromeMouseGesture()
    }
    if performNativeWindowDragIfNeeded(for: event) {
      return
    }

    if forwardChromeMouseEvent(event) {
      return
    }
    super.sendEvent(event)
  }

  // AppKit can consume left clicks in the transparent native title bar even
  // when hitTest resolves to FlutterView. Route only Flutter chrome controls
  // through their controller, retaining the same responder until mouse-up so
  // dragging a tab or releasing outside the chrome cannot strand a pointer.
  @discardableResult
  func forwardChromeMouseEvent(_ event: NSEvent) -> Bool {
    if let responder = chromeMouseResponder {
      switch event.type {
      case .leftMouseDragged:
        responder.mouseDragged(with: event)
        return true
      case .leftMouseUp:
        defer { endChromeMouseGesture() }
        responder.mouseUp(with: event)
        return true
      default:
        break
      }
    }
    guard event.type == .leftMouseDown,
      let controller = contentViewController
    else { return false }
    let screenPoint = convertPoint(toScreen: event.locationInWindow)
    let topPoint = NSPoint(x: screenPoint.x - frame.minX,
                          y: frame.maxY - screenPoint.y)
    guard topPoint.x >= 0, topPoint.x < frame.width,
      topPoint.y >= 0, topPoint.y < configuredChromeHeight,
      !shouldStartNativeWindowDrag(atMouseLocation: screenPoint),
      !standardWindowButtonFramesInScreenCoordinates().contains(where: {
        $0.contains(screenPoint)
      })
    else { return false }
    // AppKit's transparent titlebar can sit outside the Flutter view's hit-test
    // area. Falling through here lets AppKit turn a tab drag into a window drag.
    // The measured chrome regions and native buttons above decide ownership;
    // keep the full gesture with Flutter even when native hit-testing is nil.
    // Prevent AppKit from moving the transparent titlebar during a Flutter
    // reorder, even when the pointer subsequently crosses a measured gap.
    movableBeforeChromeGesture = isMovable
    isMovable = false
    if !isKeyWindow {
      makeKeyAndOrderFront(nil)
    }
    chromeMouseResponder = controller
    controller.mouseDown(with: event)
    return true
  }

  @discardableResult
  func performNativeWindowDragIfNeeded(for event: NSEvent) -> Bool {
    guard event.type == .leftMouseDown else {
      return false
    }
    let eventMouseLocation = convertPoint(toScreen: event.locationInWindow)
    guard shouldStartNativeWindowDrag(atMouseLocation: eventMouseLocation) else {
      return false
    }

    let previousMovable = isMovable
    isMovable = true
    defer { isMovable = previousMovable }
    performDrag(with: event)
    return true
  }

  override func becomeKey() {
    super.becomeKey()
    centerTrafficLightButtonsInChromeBar()
  }

  override var title: String {
    didSet {
      // AppKit can reset only the zoom button during setTitle without notifying
      // our frame observers. Restore it before returning to the display loop;
      // waiting for update() leaves a visible jump during CLI title animations.
      centerTrafficLightButtonsInChromeBar()
    }
  }

  override func update() {
    super.update()
    // AppKit can also reconfigure the zoom button without a frame notification.
    // Finish the same native update with all three buttons in their final positions.
    centerTrafficLightButtonsInChromeBar()
  }

  @objc func draggingEntered(_ sender: any NSDraggingInfo) -> NSDragOperation {
    osc72DropDecision = []
    reportOsc72DragEvent(sender, phase: "move")
    return []
  }

  @objc func draggingUpdated(_ sender: any NSDraggingInfo) -> NSDragOperation {
    reportOsc72DragEvent(sender, phase: "move")
    return supportedOsc72Operation(sender.draggingSourceOperationMask)
  }

  @objc func draggingExited(_ sender: (any NSDraggingInfo)?) {
    guard let target = osc72DropTarget else {
      return
    }
    windowBridgeChannel?.invokeMethod(
      "osc72DragEvent",
      arguments: [
        "phase": "leave",
        "sessionId": target.sessionId,
        "mimeTypes": [String](),
        "x": -1.0,
        "y": -1.0,
        "operations": 0
      ]
    )
    osc72DropDecision = []
  }

  @objc func performDragOperation(_ sender: any NSDraggingInfo) -> Bool {
    guard
      let target = osc72DropTarget,
      !supportedOsc72Operation(sender.draggingSourceOperationMask).isEmpty,
      let payload = captureOsc72DropPayload(sender.draggingPasteboard, target: target)
    else {
      return false
    }
    let dropId = UUID().uuidString
    osc72DropPayloads[dropId] = payload
    reportOsc72DragEvent(sender, phase: "drop", dropId: dropId, mimeTypes: payload.mimeTypes)
    return true
  }

  @objc func paste(_ sender: Any?) {
    windowBridgeChannel?.invokeMethod("nativePaste", arguments: nil)
  }

  @objc func pasteAsPlainText(_ sender: Any?) {
    windowBridgeChannel?.invokeMethod("nativePaste", arguments: nil)
  }

  override func selectAll(_ sender: Any?) {
    // The Flutter text input plugin is an NSTextView. When it is the native
    // field editor, AppKit can satisfy the XIB's selectAll: action without
    // updating the framework's EditableText selection.
    windowBridgeChannel?.invokeMethod("nativeSelectAll", arguments: nil)
  }

  @objc func openTerminalAtFolder(_ sender: Any?) {
    windowBridgeChannel?.invokeMethod("nativeOpenTerminalAtFolder", arguments: nil)
  }

  @objc func openNewTab(_ sender: Any?) {
    windowBridgeChannel?.invokeMethod(
      "nativeAppAction",
      arguments: ["action": "newTab"]
    )
  }

  @objc func closeTerminalTab(_ sender: Any?) {
    windowBridgeChannel?.invokeMethod(
      "nativeAppAction",
      arguments: ["action": "closeTab"]
    )
  }

  @objc func openSshSession(_ sender: Any?) {
    windowBridgeChannel?.invokeMethod(
      "nativeAppAction",
      arguments: ["action": "newSshSession"]
    )
  }

  @objc func openSettings(_ sender: Any?) {
    windowBridgeChannel?.invokeMethod(
      "nativeAppAction",
      arguments: ["action": "settings"]
    )
  }

  @objc func performFindPanelAction(_ sender: Any?) {
    let tag = (sender as? NSMenuItem)?.tag ?? 1
    windowBridgeChannel?.invokeMethod("nativeFind", arguments: ["tag": tag])
  }

  func bindNativeEditingMenuItems(in providedMenu: NSMenu? = NSApp.mainMenu) {
    guard let mainMenu = providedMenu else {
      return
    }
    for item in mainMenu.items {
      guard item.title == "Edit", let editMenu = item.submenu else {
        continue
      }
      for editItem in editMenu.items {
        switch editItem.title {
        case "Paste":
          editItem.target = self
          editItem.action = #selector(paste(_:))
        case "Paste and Match Style":
          editItem.target = self
          editItem.action = #selector(pasteAsPlainText(_:))
        case "Select All":
          editItem.target = self
          editItem.action = #selector(selectAll(_:))
        default:
          continue
        }
      }
    }
  }

  func bindNativeSettingsMenuItem(in providedMenu: NSMenu? = NSApp.mainMenu) {
    guard
      let mainMenu = providedMenu,
      let appMenuItem = mainMenu.items.first
    else {
      return
    }
    let appMenu = appMenuItem.submenu ?? NSMenu(title: appMenuItem.title)
    appMenuItem.submenu = appMenu
    let settingsTitles = Set([
      "Settings…",
      "Settings...",
      "Preferences…",
      "Preferences..."
    ])
    let settingsItem: NSMenuItem
    if let existing = appMenu.items.first(where: { settingsTitles.contains($0.title) }) {
      settingsItem = existing
    } else {
      settingsItem = NSMenuItem(
        title: "Settings…",
        action: #selector(openSettings(_:)),
        keyEquivalent: ","
      )
      appMenu.insertItem(settingsItem, at: min(1, appMenu.items.count))
    }
    settingsItem.title = "Settings…"
    settingsItem.target = self
    settingsItem.action = #selector(openSettings(_:))
    settingsItem.keyEquivalent = ","
    settingsItem.keyEquivalentModifierMask = [.command]
    settingsItem.isEnabled = true
  }

  func bindNativeTerminalFolderMenuItem(in providedMenu: NSMenu? = NSApp.mainMenu) {
    guard let mainMenu = providedMenu else {
      return
    }
    let fileMenuItem: NSMenuItem
    let fileMenu: NSMenu
    if let existing = mainMenu.items.first(where: { $0.title == "File" }) {
      fileMenuItem = existing
      fileMenu = existing.submenu ?? NSMenu(title: "File")
      fileMenuItem.submenu = fileMenu
    } else {
      fileMenuItem = NSMenuItem(title: "File", action: nil, keyEquivalent: "")
      fileMenu = NSMenu(title: "File")
      fileMenuItem.submenu = fileMenu
      mainMenu.insertItem(fileMenuItem, at: min(1, mainMenu.items.count))
    }

    let folderItemTitles = Set([
      "New Tab at Folder…",
      "Open Terminal at Folder…"
    ])
    let newTabAtFolderItem: NSMenuItem
    if let existing = fileMenu.items.first(where: { folderItemTitles.contains($0.title) }) {
      newTabAtFolderItem = existing
    } else {
      newTabAtFolderItem = NSMenuItem(
        title: "New Tab at Folder…",
        action: #selector(openTerminalAtFolder(_:)),
        keyEquivalent: "o"
      )
      fileMenu.insertItem(newTabAtFolderItem, at: 0)
    }
    newTabAtFolderItem.title = "New Tab at Folder…"
    newTabAtFolderItem.target = self
    newTabAtFolderItem.action = #selector(openTerminalAtFolder(_:))
    newTabAtFolderItem.keyEquivalent = "o"
    newTabAtFolderItem.keyEquivalentModifierMask = [.command]
  }

  func bindNativeTerminalSessionMenuItems(in providedMenu: NSMenu? = NSApp.mainMenu) {
    guard let mainMenu = providedMenu else {
      return
    }
    let fileMenuItem: NSMenuItem
    let fileMenu: NSMenu
    if let existing = mainMenu.items.first(where: { $0.title == "File" }) {
      fileMenuItem = existing
      fileMenu = existing.submenu ?? NSMenu(title: "File")
      fileMenuItem.submenu = fileMenu
    } else {
      fileMenuItem = NSMenuItem(title: "File", action: nil, keyEquivalent: "")
      fileMenu = NSMenu(title: "File")
      fileMenuItem.submenu = fileMenu
      mainMenu.insertItem(fileMenuItem, at: min(1, mainMenu.items.count))
    }

    let localTitles = Set(["New Tab", "New Local Terminal", "New Local Terminal…"])
    let localItem: NSMenuItem
    if let existing = fileMenu.items.first(where: { localTitles.contains($0.title) }) {
      localItem = existing
    } else {
      localItem = NSMenuItem(
        title: "New Tab",
        action: #selector(openNewTab(_:)),
        keyEquivalent: "t"
      )
      fileMenu.insertItem(localItem, at: 0)
    }
    localItem.title = "New Tab"
    localItem.target = self
    localItem.action = #selector(openNewTab(_:))
    localItem.keyEquivalent = "t"
    localItem.keyEquivalentModifierMask = [.command]

    let sshTitles = Set(["New SSH Session", "New SSH Session…"])
    let sshItem: NSMenuItem
    if let existing = fileMenu.items.first(where: { sshTitles.contains($0.title) }) {
      sshItem = existing
    } else {
      sshItem = NSMenuItem(
        title: "New SSH Session…",
        action: #selector(openSshSession(_:)),
        keyEquivalent: "t"
      )
      fileMenu.insertItem(sshItem, at: min(1, fileMenu.items.count))
    }
    sshItem.title = "New SSH Session…"
    sshItem.target = self
    sshItem.action = #selector(openSshSession(_:))
    sshItem.keyEquivalent = "t"
    sshItem.keyEquivalentModifierMask = [.command, .shift]

    let closeItem = fileMenu.items.first(where: { $0.title == "Close Tab" })
      ?? NSMenuItem(title: "Close Tab", action: #selector(closeTerminalTab(_:)), keyEquivalent: "w")
    if closeItem.menu == nil {
      fileMenu.addItem(closeItem)
    }
    closeItem.target = self
    closeItem.action = #selector(closeTerminalTab(_:))
    closeItem.keyEquivalent = "w"
    closeItem.keyEquivalentModifierMask = [.command]
  }

  private func configureOsc72DropTarget(
    arguments: Any?,
    result: @escaping FlutterResult
  ) {
    guard let arguments = arguments as? [String: Any] else {
      result(FlutterMethodNotImplemented)
      return
    }
    let enabled = arguments["enabled"] as? Bool ?? false
    guard enabled else {
      unregisterDraggedTypes()
      osc72DropTarget = nil
      osc72DropDecision = []
      osc72DropPayloads.removeAll()
      result(nil)
      return
    }
    guard
      let sessionId = arguments["sessionId"] as? String,
      !sessionId.isEmpty,
      let rawMimeTypes = arguments["mimeTypes"] as? [String]
    else {
      result(
        FlutterError(
          code: "invalid_osc72_target",
          message: "OSC 72 target session and MIME types are required",
          details: nil
        )
      )
      return
    }
    let mimeTypes = Array(Set(rawMimeTypes.filter { !$0.isEmpty })).sorted()
    let pasteboardTypes = Set(mimeTypes.flatMap(Self.osc72PasteboardTypes))
    guard !pasteboardTypes.isEmpty else {
      result(
        FlutterError(
          code: "unsupported_osc72_mime",
          message: "No requested MIME type maps to a macOS pasteboard type",
          details: nil
        )
      )
      return
    }
    osc72DropTarget = Osc72DropTarget(sessionId: sessionId, mimeTypes: mimeTypes)
    osc72DropDecision = []
    registerForDraggedTypes(Array(pasteboardTypes))
    result(nil)
  }

  private func requestUserAttention(
    arguments: Any?,
    result: @escaping FlutterResult
  ) {
    guard
      let arguments = arguments as? [String: Any],
      let rawType = arguments["type"] as? String,
      let type = Self.userAttentionType(for: rawType)
    else {
      result(
        FlutterError(
          code: "invalid_attention_type",
          message: "User-attention type must be critical or informational",
          details: nil
        )
      )
      return
    }
    let requestId = NSApp.requestUserAttention(type)
    attentionRequestIds.insert(requestId)
    result(requestId)
  }

  private func cancelUserAttention(
    arguments: Any?,
    result: @escaping FlutterResult
  ) {
    guard
      let arguments = arguments as? [String: Any],
      let requestId = arguments["requestId"] as? Int,
      requestId >= 0
    else {
      result(
        FlutterError(
          code: "invalid_attention_request_id",
          message: "User-attention request ID is missing or invalid",
          details: nil
        )
      )
      return
    }
    if attentionRequestIds.remove(requestId) != nil {
      NSApp.cancelUserAttentionRequest(requestId)
    }
    result(nil)
  }

  static func osc72PasteboardTypes(for mimeType: String) -> [NSPasteboard.PasteboardType] {
    switch mimeType.lowercased() {
    case "text/plain":
      return [.string]
    case "text/uri-list":
      return [.fileURL, .URL]
    default:
      return [NSPasteboard.PasteboardType(mimeType)]
    }
  }

  private func setOsc72DropDecision(arguments: Any?, result: @escaping FlutterResult) {
    guard
      let arguments = arguments as? [String: Any],
      let operation = arguments["operation"] as? Int
    else {
      result(FlutterMethodNotImplemented)
      return
    }
    osc72DropDecision = switch operation {
    case 1: .copy
    case 2: .move
    default: []
    }
    result(nil)
  }

  private func supportedOsc72Operation(_ source: NSDragOperation) -> NSDragOperation {
    if osc72DropDecision.contains(.move), source.contains(.move) {
      return .move
    }
    if osc72DropDecision.contains(.copy), source.contains(.copy) {
      return .copy
    }
    return []
  }

  private func offeredOsc72MimeTypes(
    _ pasteboard: NSPasteboard,
    target: Osc72DropTarget
  ) -> [String] {
    target.mimeTypes.filter { mimeType in
      Self.osc72PasteboardTypes(for: mimeType).contains { pasteboard.availableType(from: [$0]) != nil }
    }
  }

  private func reportOsc72DragEvent(
    _ sender: any NSDraggingInfo,
    phase: String,
    dropId: String? = nil,
    mimeTypes explicitMimeTypes: [String]? = nil
  ) {
    guard let target = osc72DropTarget else {
      return
    }
    let point = sender.draggingLocation
    let contentHeight = contentView?.bounds.height ?? frame.height
    let mimeTypes = explicitMimeTypes ?? offeredOsc72MimeTypes(sender.draggingPasteboard, target: target)
    var arguments: [String: Any] = [
      "phase": phase,
      "sessionId": target.sessionId,
      "mimeTypes": mimeTypes,
      "x": Double(point.x),
      "y": Double(contentHeight - point.y),
      "operations": Self.osc72OperationMask(sender.draggingSourceOperationMask)
    ]
    if let dropId {
      arguments["dropId"] = dropId
    }
    windowBridgeChannel?.invokeMethod("osc72DragEvent", arguments: arguments)
  }

  static func osc72OperationMask(_ operations: NSDragOperation) -> Int {
    var value = 0
    if operations.contains(.copy) {
      value |= 1
    }
    if operations.contains(.move) {
      value |= 2
    }
    return value
  }

  static func osc72UriListData(_ urls: [URL]) -> Data? {
    urls
      .map(\.absoluteString)
      .joined(separator: "\r\n")
      .appending(urls.isEmpty ? "" : "\r\n")
      .data(using: .utf8)
  }

  static func osc72ReadRange(offset: Int, maxBytes: Int, dataCount: Int) -> Range<Int>? {
    guard offset >= 0, maxBytes > 0, maxBytes <= 3072, offset <= dataCount else {
      return nil
    }
    return offset..<min(offset + maxBytes, dataCount)
  }

  private func captureOsc72DropPayload(
    _ pasteboard: NSPasteboard,
    target: Osc72DropTarget
  ) -> Osc72DropPayload? {
    let offered = offeredOsc72MimeTypes(pasteboard, target: target)
    var dataByMimeType: [String: Data] = [:]
    var totalBytes = 0
    for mimeType in offered {
      let data: Data?
      switch mimeType.lowercased() {
      case "text/plain":
        data = pasteboard.string(forType: .string)?.data(using: .utf8)
      case "text/uri-list":
        let urlObjects = pasteboard.readObjects(
          forClasses: [NSURL.self],
          options: [.urlReadingFileURLsOnly: true]
        ) ?? []
        let urls = urlObjects.compactMap { object -> URL? in
          (object as? NSURL).map { $0 as URL }
        }
        data = Self.osc72UriListData(urls)
      default:
        data = pasteboard.data(forType: NSPasteboard.PasteboardType(mimeType))
      }
      guard let data else {
        continue
      }
      totalBytes += data.count
      guard totalBytes <= Self.maxOsc72DropBytes else {
        return nil
      }
      dataByMimeType[mimeType] = data
    }
    let mimeTypes = offered.filter { dataByMimeType[$0] != nil }
    guard !mimeTypes.isEmpty else {
      return nil
    }
    return Osc72DropPayload(mimeTypes: mimeTypes, dataByMimeType: dataByMimeType)
  }

  private func readOsc72DropData(arguments: Any?, result: @escaping FlutterResult) {
    guard
      let arguments = arguments as? [String: Any],
      let dropId = arguments["dropId"] as? String,
      let mimeType = arguments["mimeType"] as? String,
      let offset = arguments["offset"] as? Int,
      let maxBytes = arguments["maxBytes"] as? Int,
      let data = osc72DropPayloads[dropId]?.dataByMimeType[mimeType],
      let range = Self.osc72ReadRange(
        offset: offset,
        maxBytes: maxBytes,
        dataCount: data.count
      )
    else {
      result(
        FlutterError(
          code: "invalid_osc72_read",
          message: "OSC 72 drop data request is invalid or expired",
          details: nil
        )
      )
      return
    }
    let end = range.upperBound
    result([
      "bytes": FlutterStandardTypedData(bytes: data.subdata(in: range)),
      "eof": end == data.count,
      "size": data.count
    ])
  }

  private func releaseOsc72Drop(arguments: Any?, result: @escaping FlutterResult) {
    guard
      let arguments = arguments as? [String: Any],
      let dropId = arguments["dropId"] as? String
    else {
      result(FlutterMethodNotImplemented)
      return
    }
    osc72DropPayloads.removeValue(forKey: dropId)
    result(nil)
  }

  private func observeTrafficLightLayoutChanges() {
    let notifications: [NSNotification.Name] = [
      NSWindow.didResizeNotification,
      NSWindow.didMoveNotification,
      NSWindow.didChangeScreenNotification,
      NSWindow.didChangeBackingPropertiesNotification,
      NSWindow.didBecomeKeyNotification,
      NSWindow.didResignKeyNotification,
      NSWindow.didEnterFullScreenNotification,
      NSWindow.didExitFullScreenNotification
    ]
    for notification in notifications {
      NotificationCenter.default.addObserver(
        self,
        selector: #selector(handleTrafficLightLayoutChange(_:)),
        name: notification,
        object: self
      )
    }
  }

  @objc private func handleTrafficLightLayoutChange(_ notification: Notification) {
    centerTrafficLightButtonsInChromeBar()
  }

  private func observeTrafficLightViews(_ views: [NSView]) {
    guard views.map(ObjectIdentifier.init) != observedTrafficLightViews.map(ObjectIdentifier.init)
    else { return }
    for observer in trafficLightLayoutObservers {
      NotificationCenter.default.removeObserver(observer)
    }
    trafficLightLayoutObservers.removeAll()
    observedTrafficLightViews = views
    for view in views {
      view.postsFrameChangedNotifications = true
      view.postsBoundsChangedNotifications = true
      for name in [NSView.frameDidChangeNotification, NSView.boundsDidChangeNotification] {
        trafficLightLayoutObservers.append(NotificationCenter.default.addObserver(
          forName: name, object: view, queue: nil
        ) { [weak self] _ in
          // OSC title/spinner updates make AppKit lay out the native buttons again.
          // Correct that layout before it is displayed, not on a later run-loop tick.
          self?.centerTrafficLightButtonsInChromeBar()
        })
      }
    }
  }

  private func centerTrafficLightButtonsInChromeBar() {
    guard !isCenteringTrafficLights else { return }
    isCenteringTrafficLights = true
    defer { isCenteringTrafficLights = false }
    let buttons = [
      standardWindowButton(.closeButton),
      standardWindowButton(.miniaturizeButton),
      standardWindowButton(.zoomButton)
    ].compactMap { $0 }
    guard let buttonSuperview = buttons.first?.superview else {
      return
    }
    observeTrafficLightViews([buttonSuperview] + buttons)
    // AppKit owns the auto-hiding fullscreen title bar.
    guard !styleMask.contains(.fullScreen) else { return }

    for button in buttons {
      guard let parent = button.superview else { continue }
      let center = parent.convert(
        NSPoint(x: 0, y: frame.height - configuredChromeHeight / 2), from: nil)
      var origin = button.frame.origin
      origin.y = center.y - button.frame.height / 2
      if origin != button.frame.origin {
        button.setFrameOrigin(origin)
      }
    }
  }

  private func shouldStartNativeWindowDrag(atMouseLocation mouseLocation: NSPoint) -> Bool {
    Self.shouldStartNativeWindowDrag(
      atMouseLocation: mouseLocation,
      windowFrame: frame,
      standardButtonFrames: standardWindowButtonFramesInScreenCoordinates(),
      sidebarWidth: sidebarChromeWidth,
      chromeHeight: configuredChromeHeight,
      draggableRegions: chromeDragRegions
    )
  }

  private func standardWindowButtonFramesInWindowCoordinates() -> [NSRect] {
    [
      NSWindow.ButtonType.closeButton,
      .miniaturizeButton,
      .zoomButton
    ].compactMap { buttonType in
      guard
        let button = standardWindowButton(buttonType),
        !button.isHidden
      else {
        return nil
      }
      return button.convert(button.bounds, to: nil)
    }
  }

  private func standardWindowButtonFramesInScreenCoordinates() -> [NSRect] {
    standardWindowButtonFramesInWindowCoordinates().map { convertToScreen($0) }
  }

  private func showNotification(arguments: Any?, result: @escaping FlutterResult) {
    guard
      let arguments = arguments as? [String: Any],
      let title = arguments["title"] as? String
    else {
      result(
        FlutterError(
          code: "invalid_notification",
          message: "Notification title is required",
          details: nil
        )
      )
      return
    }

    let body = arguments["body"] as? String
    let identifier = arguments["identifier"] as? String ?? UUID().uuidString
    let expiresAfterMs = arguments["expiresAfterMs"] as? Int
    let center = UNUserNotificationCenter.current()
    center.requestAuthorization(options: [.alert, .sound]) { granted, error in
      if let error {
        DispatchQueue.main.async {
          result(
            FlutterError(
              code: "notification_authorization_request_failed",
              message: error.localizedDescription,
              details: nil
            )
          )
        }
        return
      }
      guard granted else {
        DispatchQueue.main.async {
          result(
            self.notificationAuthorizationFailedError(
              message: "Notifications are disabled for Trail in System Settings."
            )
          )
        }
        return
      }

      let content = UNMutableNotificationContent()
      content.title = title
      if let body, !body.isEmpty {
        content.body = body
      }
      content.sound = .default

      let request = UNNotificationRequest(
        identifier: identifier,
        content: content,
        trigger: nil
      )
      center.add(request) { error in
        DispatchQueue.main.async {
          if let error {
            result(
              FlutterError(
                code: "notification_delivery_failed",
                message: error.localizedDescription,
                details: nil
              )
            )
            return
          }
          self.notificationExpiryWorkItems.removeValue(forKey: identifier)?.cancel()
          if let expiresAfterMs, expiresAfterMs > 0 {
            let expiryWorkItem = DispatchWorkItem { [weak self] in
              center.removePendingNotificationRequests(withIdentifiers: [identifier])
              center.removeDeliveredNotifications(withIdentifiers: [identifier])
              self?.notificationExpiryWorkItems.removeValue(forKey: identifier)
            }
            self.notificationExpiryWorkItems[identifier] = expiryWorkItem
            DispatchQueue.main.asyncAfter(
              deadline: .now() + .milliseconds(expiresAfterMs),
              execute: expiryWorkItem
            )
          }
          result(nil)
        }
      }
    }
  }

  static func clipboardMimeTypes(_ pasteboard: NSPasteboard) -> [String] {
    Array(
      Set(
        (pasteboard.types ?? [])
          .map(Self.mime(forPasteboardType:))
          .filter(Self.isMimeType)
      )
    ).sorted()
  }

  static func writeClipboardEntries(
    _ entries: [(NSPasteboard.PasteboardType, Data)],
    to pasteboard: NSPasteboard
  ) -> Bool {
    let item = NSPasteboardItem()
    for (type, data) in entries where !item.setData(data, forType: type) {
      return false
    }
    pasteboard.clearContents()
    return pasteboard.writeObjects([item])
  }

  static func itermClipboardPasteboardName(for selection: String) -> NSPasteboard.Name {
    switch selection {
    case "find":
      return .find
    case "font":
      return .font
    default:
      return .general
    }
  }

  private func writeClipboardText(arguments: Any?, result: @escaping FlutterResult) {
    guard
      let arguments = arguments as? [String: Any],
      let text = arguments["text"] as? String,
      text.utf8.count <= 4 * 1024 * 1024,
      let selection = arguments["selection"] as? String,
      ["c", "find", "font"].contains(selection)
    else {
      result(FlutterError(code: "invalid_clipboard_text", message: "Clipboard text request is invalid", details: nil))
      return
    }
    let name = Self.itermClipboardPasteboardName(for: selection)
    let pasteboard = name == .general ? NSPasteboard.general : NSPasteboard(name: name)
    pasteboard.clearContents()
    guard pasteboard.setString(text, forType: .string) else {
      result(FlutterError(code: "clipboard_text_write_failed", message: "macOS rejected clipboard text", details: nil))
      return
    }
    result(nil)
  }

  private func writeClipboardMime(arguments: Any?, result: @escaping FlutterResult) {
    guard
      let arguments = arguments as? [String: Any],
      let rawItems = arguments["items"] as? [[String: Any]],
      !rawItems.isEmpty,
      rawItems.count <= 64
    else {
      result(FlutterError(code: "invalid_clipboard_mime", message: "Clipboard MIME items are invalid", details: nil))
      return
    }
    var entries: [(NSPasteboard.PasteboardType, Data)] = []
    var totalBytes = 0
    for rawItem in rawItems {
      guard
        let mime = rawItem["mime"] as? String,
        !mime.isEmpty,
        mime.utf8.count <= 255,
        let typedData = rawItem["data"] as? FlutterStandardTypedData
      else {
        result(FlutterError(code: "invalid_clipboard_mime", message: "Clipboard MIME entry is invalid", details: nil))
        return
      }
      let data = typedData.data
      totalBytes += data.count
      guard totalBytes <= 4 * 1024 * 1024 else {
        result(FlutterError(code: "clipboard_mime_too_large", message: "Clipboard MIME payload exceeds the limit", details: nil))
        return
      }
      entries.append((Self.pasteboardType(forMime: mime), data))
      if let aliases = rawItem["aliases"] as? [String] {
        for alias in aliases.prefix(16) where !alias.isEmpty && alias.utf8.count <= 255 {
          entries.append((Self.pasteboardType(forMime: alias), data))
        }
      }
    }
    let pasteboard = NSPasteboard.general
    guard Self.writeClipboardEntries(entries, to: pasteboard) else {
      result(FlutterError(code: "clipboard_mime_write_failed", message: "macOS rejected clipboard MIME transaction", details: nil))
      return
    }
    result(nil)
  }

  private func readClipboardMime(arguments: Any?, result: @escaping FlutterResult) {
    guard
      let arguments = arguments as? [String: Any],
      let patterns = arguments["mimeTypes"] as? [String],
      !patterns.isEmpty,
      patterns.count <= 64
    else {
      result(FlutterError(code: "invalid_clipboard_mime", message: "Clipboard MIME request is invalid", details: nil))
      return
    }
    let pasteboard = NSPasteboard.general
    var items: [[String: Any]] = []
    var seen = Set<String>()
    var totalBytes = 0
    for type in pasteboard.types ?? [] {
      let mime = Self.mime(forPasteboardType: type)
      guard
        Self.isMimeType(mime),
        !seen.contains(mime),
        patterns.contains(where: { Self.mimePattern($0, matches: mime) })
      else {
        continue
      }
      guard let data = pasteboard.data(forType: type) else { continue }
      totalBytes += data.count
      guard totalBytes <= 4 * 1024 * 1024 else {
        result(FlutterError(code: "clipboard_mime_too_large", message: "Clipboard MIME payload exceeds the limit", details: nil))
        return
      }
      seen.insert(mime)
      items.append(["mime": mime, "data": FlutterStandardTypedData(bytes: data)])
      if items.count >= 64 { break }
    }
    result(["items": items])
  }

  private func closeNotification(arguments: Any?, result: @escaping FlutterResult) {
    guard
      let arguments = arguments as? [String: Any],
      let identifier = arguments["identifier"] as? String,
      !identifier.isEmpty
    else {
      result(
        FlutterError(
          code: "invalid_notification",
          message: "Notification identifier is required",
          details: nil
        )
      )
      return
    }
    notificationExpiryWorkItems.removeValue(forKey: identifier)?.cancel()
    let center = UNUserNotificationCenter.current()
    center.removePendingNotificationRequests(withIdentifiers: [identifier])
    center.removeDeliveredNotifications(withIdentifiers: [identifier])
    result(nil)
  }

  func notificationAuthorizationFailedError(message: String) -> FlutterError {
    FlutterError(
      code: "notification_authorization_failed",
      message: message,
      details: nil
    )
  }
}
