import 'dart:async';
import 'dart:convert';

import 'package:app/features/ai/terminal_ai_message.dart';
import 'package:app/features/config/local_terminal_config_models.dart';
import 'package:app/features/config/local_terminal_config_repository.dart';
import 'package:app/features/preferences/app_preferences_models.dart';
import 'package:app/features/profiles/profile_models.dart';
import 'package:app/features/sessions/session_controller.dart';
import 'package:app/features/sessions/session_ports.dart';
import 'package:app/features/sessions/session_state.dart';
import 'package:app/features/shell/shell_action_registry.dart';
import 'package:app/features/shell/shell_screen.dart';
import 'package:app/features/shell/window_bridge.dart';
import 'package:app/features/terminal/terminal_viewport.dart';
import 'package:app/ui/components/app_notifications.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ianvs_pty/ianvs_pty.dart';

import '../support/desktop_test_platform.dart';
import '../support/fake_pty_backend.dart';
import '../support/memory_app_preferences_repository.dart';
import '../support/memory_profile_repository.dart';
import '../support/no_io_local_terminal_layout_repository.dart';
import '../support/no_io_sampled_recording_library.dart';

Future<void> _pumpShellScreen(
  WidgetTester tester, {
  required FakePtyBackend fakeBindings,
  ThemeMode themeMode = ThemeMode.light,
  bool desktopNotifications = false,
  TerminalAppPreferencesDocument? preferences,
  MemoryAppPreferencesRepository? preferencesRepository,
  LocalTerminalConfigRepository? localConfigRepository,
  Future<String> Function()? clipboardPaste,
  SessionClipboardTextWrite? clipboardTextWrite,
  SessionClipboardMimeWrite? clipboardMimeWrite,
  SessionClipboardMimeRead? clipboardMimeRead,
  SessionClipboardMimeTypeList? clipboardMimeTypeList,
  ShellNotificationSender? notificationSender,
  ShellNotificationCloser? notificationCloser,
  ShellFileDownloadWriter? fileDownloadWriter,
  ShellExternalUrlOpener? externalUrlOpener,
  ShellUserAttentionBridge? userAttentionBridge,
  bool? shellAnimationsEnabled,
  ShellClock? clock,
  ValueListenable<bool>? shellMounted,
}) async {
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        ptySessionBackendProvider.overrideWithValue(fakeBindings),
        profileRepositoryProvider.overrideWithValue(
          MemoryProfileRepository(
            TerminalProfilesDocument(profiles: [defaultTerminalProfile()]),
          ),
        ),
        appPreferencesRepositoryProvider.overrideWithValue(
          preferencesRepository ?? MemoryAppPreferencesRepository(preferences),
        ),
        localTerminalConfigRepositoryProvider.overrideWithValue(
          localConfigRepository ?? _MemoryLocalTerminalConfigRepository(null),
        ),
        sampledRecordingLibraryProvider.overrideWithValue(
          noIoSampledRecordingLibrary(),
        ),
        localTerminalLayoutRepositoryProvider.overrideWithValue(
          noIoLocalTerminalLayoutRepository(),
        ),
        if (clipboardPaste != null)
          sessionClipboardPasteProvider.overrideWithValue(clipboardPaste),
        if (clipboardTextWrite != null)
          sessionClipboardTextWriteProvider.overrideWithValue(
            clipboardTextWrite,
          ),
        if (clipboardMimeWrite != null)
          sessionClipboardMimeWriteProvider.overrideWithValue(
            clipboardMimeWrite,
          ),
        if (clipboardMimeRead != null)
          sessionClipboardMimeReadProvider.overrideWithValue(clipboardMimeRead),
        if (clipboardMimeTypeList != null)
          sessionClipboardMimeTypeListProvider.overrideWithValue(
            clipboardMimeTypeList,
          ),
        if (notificationSender != null)
          shellNotificationSenderProvider.overrideWithValue(notificationSender),
        if (notificationCloser != null)
          shellNotificationCloserProvider.overrideWithValue(notificationCloser),
        if (fileDownloadWriter != null)
          shellFileDownloadWriterProvider.overrideWithValue(fileDownloadWriter),
        if (externalUrlOpener != null)
          shellExternalUrlOpenerProvider.overrideWithValue(externalUrlOpener),
        if (userAttentionBridge != null)
          shellUserAttentionBridgeProvider.overrideWithValue(
            userAttentionBridge,
          ),
        if (shellAnimationsEnabled != null)
          shellAnimationsEnabledProvider.overrideWithValue(
            shellAnimationsEnabled,
          ),
        if (clock != null) shellClockProvider.overrideWithValue(clock),
      ],
      child: MaterialApp(
        theme: ThemeData.light().copyWith(
          splashFactory: NoSplash.splashFactory,
          platform: desktopNotifications ? TargetPlatform.macOS : null,
        ),
        darkTheme: ThemeData.dark().copyWith(
          splashFactory: NoSplash.splashFactory,
          platform: desktopNotifications ? TargetPlatform.macOS : null,
        ),
        themeMode: themeMode,
        builder: (context, child) => desktopNotifications
            ? AppNotificationHost(
                topInset: ShellScreen.desktopChromeHeight,
                child: child!,
              )
            : child!,
        home: shellMounted == null
            ? const ShellScreen()
            : ValueListenableBuilder<bool>(
                valueListenable: shellMounted,
                builder: (context, mounted, _) =>
                    mounted ? const ShellScreen() : const SizedBox.shrink(),
              ),
      ),
    ),
  );
  await tester.pump();
  await tester.pumpAndSettle();
}

final class _RecordingUserAttentionBridge implements ShellUserAttentionBridge {
  final List<NativeUserAttentionType> requests = <NativeUserAttentionType>[];
  final List<int> cancellations = <int>[];
  int _nextRequestId = 100;

  @override
  Future<int?> request(NativeUserAttentionType type) async {
    requests.add(type);
    return _nextRequestId++;
  }

  @override
  Future<void> cancel(int requestId) async {
    cancellations.add(requestId);
  }
}

final class _PendingUserAttentionBridge implements ShellUserAttentionBridge {
  final List<NativeUserAttentionType> requests = <NativeUserAttentionType>[];
  final List<Completer<int?>> pendingRequests = <Completer<int?>>[];

  @override
  Future<int?> request(NativeUserAttentionType type) {
    requests.add(type);
    final completer = Completer<int?>();
    pendingRequests.add(completer);
    return completer.future;
  }

  @override
  Future<void> cancel(int requestId) async {}
}

RenderTerminalViewport _renderTerminalViewportForPane(
  WidgetTester tester,
  String sessionId,
) {
  final paneRect = tester.getRect(find.byKey(Key('shell-pane-$sessionId')));
  return tester.allRenderObjects.whereType<RenderTerminalViewport>().firstWhere(
    (renderObject) {
      final topLeft = renderObject.localToGlobal(Offset.zero);
      return paneRect.contains(topLeft + const Offset(1, 1));
    },
  );
}

class _MemoryLocalTerminalConfigRepository
    extends LocalTerminalConfigRepository {
  _MemoryLocalTerminalConfigRepository(this._document);

  LocalTerminalConfigDocument? _document;
  final List<LocalTerminalConfigDocument> savedDocuments = [];

  @override
  Future<LocalTerminalConfigDocument?> load() async => _document;

  @override
  Future<void> save(LocalTerminalConfigDocument document) async {
    savedDocuments.add(document);
    _document = document;
  }
}

Future<void> _openCommandMenu(WidgetTester tester) async {
  await tester.tap(find.byKey(const Key('shell-chrome-menu')));
  await tester.pumpAndSettle();
}

Future<void> _tapCommandMenuAction(WidgetTester tester, Key key) async {
  await _openCommandMenu(tester);
  await tester.ensureVisible(find.byKey(key));
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(key));
  await tester.pumpAndSettle();
}

Future<void> _openTabContextMenu(
  WidgetTester tester, {
  String sessionId = '1',
}) async {
  await tester.tap(
    find.byKey(Key('shell-tab-$sessionId')),
    buttons: kSecondaryButton,
  );
  await tester.pumpAndSettle();
}

Future<void> _tapTabContextMenuAction(
  WidgetTester tester,
  String label, {
  String sessionId = '1',
}) async {
  await _openTabContextMenu(tester, sessionId: sessionId);
  final action = find.text(label);
  await tester.ensureVisible(action);
  await tester.pumpAndSettle();
  await tester.tap(action);
  await tester.pumpAndSettle();
}

Future<void> _tapActivePaneZoomAction(WidgetTester tester) async {
  final container = ProviderScope.containerOf(
    tester.element(find.byType(ShellScreen)),
  );
  final sessionId = container.read(sessionControllerProvider).activeSessionId!;
  final action = find.byKey(Key('shell-pane-action-zoom-$sessionId'));
  await tester.ensureVisible(action);
  await tester.pumpAndSettle();
  await tester.tap(action);
  await tester.pumpAndSettle();
}

Future<void> _sendMetaShortcut(
  WidgetTester tester,
  LogicalKeyboardKey key,
) async {
  await tester.sendKeyDownEvent(LogicalKeyboardKey.metaLeft, platform: 'macos');
  await tester.sendKeyDownEvent(key, platform: 'macos');
  await tester.sendKeyUpEvent(key, platform: 'macos');
  await tester.sendKeyUpEvent(LogicalKeyboardKey.metaLeft, platform: 'macos');
  await tester.pumpAndSettle();
}

Future<void> _chooseDefaultLocalSession(WidgetTester tester) async {
  if (find.byKey(const Key('new-session-launcher')).evaluate().isEmpty) {
    return;
  }
  await tester.tap(find.byKey(const Key('new-local-session-default')));
  await tester.pumpAndSettle();
}

Future<void> _invokeNativeWindowBridge(
  WidgetTester tester,
  MethodCall call,
) async {
  await _dispatchNativeWindowBridge(tester, call);
  await tester.pumpAndSettle();
}

Future<void> _dispatchNativeWindowBridge(WidgetTester tester, MethodCall call) {
  const codec = StandardMethodCodec();
  return tester.binding.defaultBinaryMessenger.handlePlatformMessage(
    'app/window_bridge',
    codec.encodeMethodCall(call),
    (_) {},
  );
}

void main() {
  setUp(() {
    WindowBridge.debugZmodemFileDialogPlatformOverride = TargetPlatform.macOS;
    addTearDown(
      () => WindowBridge.debugZmodemFileDialogPlatformOverride = null,
    );
  });

  desktopTestWidgets('opening the new-tab sheet releases terminal text input', (
    tester,
  ) async {
    final textInputMethods = <String>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.textInput,
      (call) async {
        textInputMethods.add(call.method);
        return null;
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.textInput,
        null,
      ),
    );

    await _pumpShellScreen(tester, fakeBindings: FakePtyBackend());
    await tester.tap(find.byType(TerminalViewport));
    await tester.pump();
    textInputMethods.clear();

    await tester.tap(find.byKey(const Key('shell-chrome-new-tab')));
    await tester.pumpAndSettle();

    expect(textInputMethods, contains('TextInput.hide'));
    expect(find.byKey(const Key('new-session-launcher')), findsOneWidget);
    expect(
      FocusManager.instance.primaryFocus?.context?.widget,
      isNot(isA<EditableText>()),
    );
  });

  desktopTestWidgets(
    'shell resizes the session from the padded terminal viewport',
    (tester) async {
      tester.view.devicePixelRatio = 2.0;
      tester.view.physicalSize = const Size(1600, 1200);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);

      final fakeBindings = FakePtyBackend();
      await _pumpShellScreen(tester, fakeBindings: fakeBindings);

      final renderObject = tester.allRenderObjects
          .whereType<RenderTerminalViewport>()
          .last;
      final viewportSize = renderObject.size;
      final resizeCall = fakeBindings.resizeCalls.last;

      expect(
        resizeCall[1],
        (viewportSize.width / renderObject.debugCellSize.width).floor(),
      );
      expect(
        resizeCall[2],
        (viewportSize.height / renderObject.debugCellSize.height).floor(),
      );
      expect(
        resizeCall[3],
        (viewportSize.width * tester.view.devicePixelRatio).round(),
      );
      expect(
        resizeCall[4],
        (viewportSize.height * tester.view.devicePixelRatio).round(),
      );
    },
  );

  desktopTestWidgets('shell applies configured terminal viewport padding', (
    tester,
  ) async {
    final fakeBindings = FakePtyBackend();

    await _pumpShellScreen(
      tester,
      fakeBindings: fakeBindings,
      localConfigRepository: _MemoryLocalTerminalConfigRepository(
        const LocalTerminalConfigDocument(
          appearance: TerminalAppAppearance(terminalViewportPadding: 20),
        ),
      ),
    );

    final viewport = tester.widget<TerminalViewport>(
      find.byType(TerminalViewport),
    );

    expect(viewport.contentPadding, const EdgeInsets.all(20));
  });

  desktopTestWidgets('local clipboard config enables copy on select', (
    tester,
  ) async {
    final fakeBindings = FakePtyBackend();

    await _pumpShellScreen(
      tester,
      fakeBindings: fakeBindings,
      localConfigRepository: _MemoryLocalTerminalConfigRepository(
        const LocalTerminalConfigDocument(
          clipboard: LocalTerminalClipboardConfig(copyOnSelect: true),
        ),
      ),
    );

    final viewport = tester.widget<TerminalViewport>(
      find.byType(TerminalViewport),
    );

    expect(viewport.copyOnSelect, isTrue);
  });

  desktopTestWidgets('defaults dialog saves OSC 52 ask policy', (tester) async {
    final fakeBindings = FakePtyBackend();
    final localConfigRepository = _MemoryLocalTerminalConfigRepository(
      const LocalTerminalConfigDocument(),
    );

    await _pumpShellScreen(
      tester,
      fakeBindings: fakeBindings,
      localConfigRepository: localConfigRepository,
    );

    await _openCommandMenu(tester);
    await tester.ensureVisible(find.text('Defaults & appearance'));
    await tester.tap(find.text('Defaults & appearance'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('defaults-section-security')));
    await tester.pumpAndSettle();
    await tester.ensureVisible(
      find.byKey(const Key('defaults-osc52-policy-dropdown')),
    );
    await tester.tap(find.byKey(const Key('defaults-osc52-policy-dropdown')));
    await tester.pumpAndSettle();
    await tester.ensureVisible(
      find.byKey(const Key('default-osc52-policy-ask')),
    );
    await tester.tap(find.byKey(const Key('default-osc52-policy-ask')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('defaults-save')));
    await tester.pumpAndSettle();

    expect(localConfigRepository.savedDocuments, isNotEmpty);
    expect(
      localConfigRepository.savedDocuments.last.clipboard.osc52,
      LocalTerminalOsc52Policy.ask,
    );
  });

  desktopTestWidgets(
    'defaults dialog enables layout restore with clear process copy',
    (tester) async {
      final localConfigRepository = _MemoryLocalTerminalConfigRepository(
        const LocalTerminalConfigDocument(
          layout: LocalTerminalLayoutConfig(restoreLayout: false),
        ),
      );

      await _pumpShellScreen(
        tester,
        fakeBindings: FakePtyBackend(),
        localConfigRepository: localConfigRepository,
      );

      await _openCommandMenu(tester);
      await tester.ensureVisible(find.text('Defaults & appearance'));
      await tester.tap(find.text('Defaults & appearance'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('defaults-section-appearance')));
      await tester.pumpAndSettle();
      final restoreToggle = find.byKey(const Key('default-restore-layout'));
      await tester.ensureVisible(restoreToggle);

      expect(find.text('Restore tabs and panes on launch'), findsOneWidget);
      expect(
        find.text(
          'Starts new shell processes and restores their folders. Running processes are not resumed.',
        ),
        findsOneWidget,
      );
      expect(tester.widget<SwitchListTile>(restoreToggle).value, isFalse);

      await tester.tap(restoreToggle);
      await tester.pump();
      expect(tester.widget<SwitchListTile>(restoreToggle).value, isTrue);
      await tester.tap(find.byKey(const Key('defaults-save')));
      await tester.pumpAndSettle();

      expect(
        localConfigRepository.savedDocuments.last.layout.restoreLayout,
        isTrue,
      );
    },
  );

  desktopTestWidgets('defaults dialog saves OSC 1337 OpenURL deny policy', (
    tester,
  ) async {
    final fakeBindings = FakePtyBackend();
    final localConfigRepository = _MemoryLocalTerminalConfigRepository(
      const LocalTerminalConfigDocument(),
    );

    await _pumpShellScreen(
      tester,
      fakeBindings: fakeBindings,
      localConfigRepository: localConfigRepository,
    );
    await _openCommandMenu(tester);
    await tester.ensureVisible(find.text('Defaults & appearance'));
    await tester.tap(find.text('Defaults & appearance'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('defaults-section-security')));
    await tester.pumpAndSettle();
    await tester.ensureVisible(
      find.byKey(const Key('defaults-open-url-policy-dropdown')),
    );
    await tester.tap(
      find.byKey(const Key('defaults-open-url-policy-dropdown')),
    );
    await tester.pumpAndSettle();
    final deny = find.byKey(
      const Key('default-osc1337-open-url-policy-disabled'),
    );
    await tester.ensureVisible(deny);
    await tester.tap(deny);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('defaults-save')));
    await tester.pumpAndSettle();

    expect(
      localConfigRepository.savedDocuments.last.hostActions.osc1337OpenUrl,
      LocalTerminalOpenUrlPolicy.disabled,
    );
  });

  desktopTestWidgets('defaults dialog explicitly enables OSC 1337 attention', (
    tester,
  ) async {
    final fakeBindings = FakePtyBackend();
    final localConfigRepository = _MemoryLocalTerminalConfigRepository(
      const LocalTerminalConfigDocument(),
    );

    await _pumpShellScreen(
      tester,
      fakeBindings: fakeBindings,
      localConfigRepository: localConfigRepository,
    );
    await _openCommandMenu(tester);
    await tester.ensureVisible(find.text('Defaults & appearance'));
    await tester.tap(find.text('Defaults & appearance'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('defaults-section-security')));
    await tester.pumpAndSettle();
    await tester.ensureVisible(
      find.byKey(const Key('defaults-request-attention-policy-dropdown')),
    );
    await tester.tap(
      find.byKey(const Key('defaults-request-attention-policy-dropdown')),
    );
    await tester.pumpAndSettle();
    final allow = find.byKey(
      const Key('default-osc1337-request-attention-policy-allow'),
    );
    await tester.ensureVisible(allow);
    await tester.tap(allow);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('defaults-save')));
    await tester.pumpAndSettle();

    expect(
      localConfigRepository
          .savedDocuments
          .last
          .hostActions
          .osc1337RequestAttention,
      LocalTerminalRequestAttentionPolicy.allow,
    );
  });

  desktopTestWidgets(
    'defaults dialog forgets OSC 1337 variable decisions on save',
    (tester) async {
      final fakeBindings = FakePtyBackend();
      final localConfigRepository = _MemoryLocalTerminalConfigRepository(
        const LocalTerminalConfigDocument(
          hostActions: LocalTerminalHostActionsConfig(
            osc1337ReportVariables: <String, LocalTerminalReportVariablePolicy>{
              'session.path': LocalTerminalReportVariablePolicy.allow,
              'user.gitBranch': LocalTerminalReportVariablePolicy.deny,
            },
          ),
        ),
      );

      await _pumpShellScreen(
        tester,
        fakeBindings: fakeBindings,
        localConfigRepository: localConfigRepository,
      );
      await _openCommandMenu(tester);
      await tester.ensureVisible(find.text('Defaults & appearance'));
      await tester.tap(find.text('Defaults & appearance'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('defaults-section-security')));
      await tester.pumpAndSettle();
      await tester.ensureVisible(
        find.byKey(const Key('defaults-manage-report-variables')),
      );
      await tester.tap(
        find.byKey(const Key('defaults-manage-report-variables')),
      );
      await tester.pumpAndSettle();
      final forget = find.byKey(
        const Key('default-osc1337-report-variable-forget-all'),
      );
      await tester.ensureVisible(forget);
      expect(
        find.descendant(
          of: find.byKey(const Key('defaults-report-variable-management')),
          matching: find.text('2 remembered · 1 allowed · 1 denied'),
        ),
        findsOneWidget,
      );
      expect(find.text('session.path'), findsOneWidget);
      expect(find.text('user.gitBranch'), findsOneWidget);
      expect(
        find.byKey(
          const ValueKey<String>(
            'default-osc1337-report-variable-policy-session.path',
          ),
        ),
        findsOneWidget,
      );
      final forgetUser = find.byKey(
        const ValueKey<String>(
          'default-osc1337-report-variable-forget-user.gitBranch',
        ),
      );
      await tester.ensureVisible(forgetUser);
      await tester.tap(forgetUser);
      await tester.pump();
      expect(
        find.descendant(
          of: find.byKey(const Key('defaults-report-variable-management')),
          matching: find.text('1 remembered · 1 allowed · 0 denied'),
        ),
        findsOneWidget,
      );
      expect(find.text('user.gitBranch'), findsNothing);
      await tester.ensureVisible(forget);
      await tester.tap(forget);
      await tester.pumpAndSettle();
      expect(
        find.descendant(
          of: find.byKey(const Key('defaults-report-variable-management')),
          matching: find.text('No remembered decisions'),
        ),
        findsOneWidget,
      );
      await tester.tap(find.byKey(const Key('defaults-save')));
      await tester.pumpAndSettle();

      expect(
        localConfigRepository
            .savedDocuments
            .last
            .hostActions
            .osc1337ReportVariables,
        isEmpty,
      );
    },
  );

  desktopTestWidgets(
    'OSC 1337 attention defaults to deny without host effects',
    (tester) async {
      final fakeBindings = FakePtyBackend();
      final attention = _RecordingUserAttentionBridge();
      await _pumpShellScreen(
        tester,
        fakeBindings: fakeBindings,
        userAttentionBridge: attention,
      );
      for (final action in <String>['yes', 'once', 'fireworks']) {
        fakeBindings.enqueueEvent(
          1,
          PtyEvent(
            kind: 'attention_request',
            sessionId: '1',
            payload: <String, Object?>{'source': 'iterm1337', 'action': action},
          ),
        );
      }
      await tester.pump(const Duration(milliseconds: 40));

      expect(attention.requests, isEmpty);
      expect(attention.cancellations, isEmpty);
      expect(find.byKey(const Key('osc1337-fireworks-1')), findsNothing);
    },
  );

  desktopTestWidgets('OSC 1337 once yes and no map to owned AppKit requests', (
    tester,
  ) async {
    final fakeBindings = FakePtyBackend();
    final attention = _RecordingUserAttentionBridge();
    var now = DateTime.utc(2026, 7, 13, 12);
    await _pumpShellScreen(
      tester,
      fakeBindings: fakeBindings,
      localConfigRepository: _MemoryLocalTerminalConfigRepository(
        const LocalTerminalConfigDocument(
          hostActions: LocalTerminalHostActionsConfig(
            osc1337RequestAttention: LocalTerminalRequestAttentionPolicy.allow,
          ),
        ),
      ),
      userAttentionBridge: attention,
      clock: () => now,
    );

    final container = ProviderScope.containerOf(
      tester.element(find.byType(ShellScreen)),
    );
    final runtime = container.read(terminalRuntimeControllerProvider);
    // Drive event delivery explicitly: adaptive idle polling can exceed 40 ms.
    // The injected shell clock independently controls the attention cooldown.

    fakeBindings.enqueueEvent(
      1,
      const PtyEvent(
        kind: 'attention_request',
        sessionId: '1',
        payload: <String, Object?>{'source': 'iterm1337', 'action': 'once'},
      ),
    );
    runtime.refreshSession('1');
    await tester.pump();
    expect(attention.requests, <NativeUserAttentionType>[
      NativeUserAttentionType.informational,
    ]);

    fakeBindings.enqueueEvent(
      1,
      const PtyEvent(
        kind: 'attention_request',
        sessionId: '1',
        payload: <String, Object?>{'source': 'iterm1337', 'action': 'once'},
      ),
    );
    runtime.refreshSession('1');
    await tester.pump();
    expect(
      attention.requests,
      <NativeUserAttentionType>[NativeUserAttentionType.informational],
      reason: 'the per-session cooldown must suppress an immediate burst',
    );

    fakeBindings.enqueueEvent(
      1,
      const PtyEvent(
        kind: 'attention_request',
        sessionId: '1',
        payload: <String, Object?>{'source': 'iterm1337', 'action': 'no'},
      ),
    );
    runtime.refreshSession('1');
    await tester.pump();
    expect(attention.cancellations, <int>[100]);

    now = now.add(const Duration(seconds: 3));
    fakeBindings.enqueueEvent(
      1,
      const PtyEvent(
        kind: 'attention_request',
        sessionId: '1',
        payload: <String, Object?>{'source': 'iterm1337', 'action': 'yes'},
      ),
    );
    runtime.refreshSession('1');
    await tester.pump();
    expect(attention.requests, <NativeUserAttentionType>[
      NativeUserAttentionType.informational,
      NativeUserAttentionType.critical,
    ]);

    fakeBindings.enqueueEvent(
      1,
      const PtyEvent(
        kind: 'attention_request',
        sessionId: '1',
        payload: <String, Object?>{'source': 'iterm1337', 'action': 'no'},
      ),
    );
    runtime.refreshSession('1');
    await tester.pump();
    expect(attention.cancellations, <int>[100, 101]);
  });

  desktopTestWidgets(
    'OSC 1337 pending requests reserve the global attention cap',
    (tester) async {
      final fakeBindings = FakePtyBackend();
      final attention = _PendingUserAttentionBridge();
      var now = DateTime.utc(2026, 7, 13, 12);
      await _pumpShellScreen(
        tester,
        fakeBindings: fakeBindings,
        localConfigRepository: _MemoryLocalTerminalConfigRepository(
          const LocalTerminalConfigDocument(
            hostActions: LocalTerminalHostActionsConfig(
              osc1337RequestAttention:
                  LocalTerminalRequestAttentionPolicy.allow,
            ),
          ),
        ),
        userAttentionBridge: attention,
        clock: () => now,
      );
      final container = ProviderScope.containerOf(
        tester.element(find.byType(ShellScreen)),
      );
      final controller = container.read(sessionControllerProvider.notifier);
      final profile = defaultTerminalProfile();
      for (var index = 0; index < 8; index += 1) {
        controller.createSession(profile);
      }
      await tester.pumpAndSettle();

      final sessionIds = container
          .read(sessionControllerProvider)
          .tabs
          .map((tab) => tab.sessionId)
          .toList(growable: false);
      expect(sessionIds, hasLength(9));
      final runtime = container.read(terminalRuntimeControllerProvider);
      for (final sessionId in sessionIds) {
        fakeBindings.enqueueEvent(
          sessionId,
          PtyEvent(
            kind: 'attention_request',
            sessionId: sessionId,
            payload: const <String, Object?>{
              'source': 'iterm1337',
              'action': 'once',
            },
          ),
        );
        runtime.refreshSession(sessionId);
        await tester.pump(const Duration(milliseconds: 40));
        now = now.add(const Duration(seconds: 1));
      }

      expect(attention.requests, hasLength(8));
      expect(attention.pendingRequests, hasLength(8));
    },
  );

  desktopTestWidgets(
    'OSC 1337 policy disable cancels owned attention immediately',
    (tester) async {
      final fakeBindings = FakePtyBackend();
      final attention = _RecordingUserAttentionBridge();
      final localConfigRepository = _MemoryLocalTerminalConfigRepository(
        const LocalTerminalConfigDocument(
          hostActions: LocalTerminalHostActionsConfig(
            osc1337RequestAttention: LocalTerminalRequestAttentionPolicy.allow,
          ),
        ),
      );
      await _pumpShellScreen(
        tester,
        fakeBindings: fakeBindings,
        localConfigRepository: localConfigRepository,
        userAttentionBridge: attention,
      );

      fakeBindings.enqueueEvent(
        1,
        const PtyEvent(
          kind: 'attention_request',
          sessionId: '1',
          payload: <String, Object?>{'source': 'iterm1337', 'action': 'once'},
        ),
      );
      await tester.pump(const Duration(milliseconds: 40));
      expect(attention.requests, <NativeUserAttentionType>[
        NativeUserAttentionType.informational,
      ]);

      await _openCommandMenu(tester);
      await tester.ensureVisible(find.text('Defaults & appearance'));
      await tester.tap(find.text('Defaults & appearance'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('defaults-section-security')));
      await tester.pumpAndSettle();
      await tester.ensureVisible(
        find.byKey(const Key('defaults-request-attention-policy-dropdown')),
      );
      await tester.tap(
        find.byKey(const Key('defaults-request-attention-policy-dropdown')),
      );
      await tester.pumpAndSettle();
      final deny = find.byKey(
        const Key('default-osc1337-request-attention-policy-disabled'),
      );
      await tester.ensureVisible(deny);
      await tester.tap(deny);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('defaults-save')));
      await tester.pumpAndSettle();

      expect(attention.cancellations, <int>[100]);
      expect(
        localConfigRepository
            .savedDocuments
            .last
            .hostActions
            .osc1337RequestAttention,
        LocalTerminalRequestAttentionPolicy.disabled,
      );
    },
  );

  desktopTestWidgets(
    'OSC 1337 fireworks is cursor-local and Reduce Motion safe',
    (tester) async {
      final fakeBindings = FakePtyBackend();
      final attention = _RecordingUserAttentionBridge();
      await _pumpShellScreen(
        tester,
        fakeBindings: fakeBindings,
        localConfigRepository: _MemoryLocalTerminalConfigRepository(
          const LocalTerminalConfigDocument(
            hostActions: LocalTerminalHostActionsConfig(
              osc1337RequestAttention:
                  LocalTerminalRequestAttentionPolicy.allow,
            ),
          ),
        ),
        userAttentionBridge: attention,
        shellAnimationsEnabled: false,
      );
      fakeBindings.setFrame(1, const <String, Object?>{
        'rows': <Object?>[
          <String, Object?>{
            'index': 10,
            'text': 'attention target',
            'style_runs': <Object?>[],
          },
        ],
        'cursor': <String, Object?>{'row': 10, 'col': 20, 'visible': true},
        'selection': null,
        'viewport_rows': 24,
        'viewport_cols': 80,
        'dirty_ranges': <Object?>[
          <String, Object?>{'start': 10, 'end': 11},
        ],
        'scrollback_offset': 0,
        'scrollback_max_offset': 0,
      });
      await tester.pump(const Duration(milliseconds: 40));
      fakeBindings.enqueueEvent(
        1,
        const PtyEvent(
          kind: 'attention_request',
          sessionId: '1',
          payload: <String, Object?>{
            'source': 'iterm1337',
            'action': 'fireworks',
          },
        ),
      );
      await tester.pump(const Duration(milliseconds: 40));

      final burst = find.byKey(const Key('osc1337-fireworks-1'));
      expect(burst, findsOneWidget);
      expect(
        find.bySemanticsLabel('Terminal requested attention'),
        findsOneWidget,
      );
      expect(
        find.descendant(of: burst, matching: find.byType(AnimatedBuilder)),
        findsNothing,
        reason: 'Reduce Motion must use the static fallback',
      );
      final burstRect = tester.getRect(burst);
      final viewportRect = tester.getRect(find.byType(TerminalViewport));
      expect(viewportRect.contains(burstRect.center), isTrue);
      expect(attention.requests, isEmpty);

      await tester.pump(const Duration(milliseconds: 450));
      expect(burst, findsNothing);
    },
  );

  desktopTestWidgets('external URL failure is visible after approved open', (
    tester,
  ) async {
    final backend = FakePtyBackend();
    await _pumpShellScreen(
      tester,
      fakeBindings: backend,
      externalUrlOpener: (_) async =>
          throw PlatformException(code: 'open_url_failed'),
    );
    backend.enqueueEvent(
      1,
      const PtyEvent(
        kind: 'open_url_request',
        sessionId: '1',
        payload: {'source': 'iterm1337', 'url': 'https://example.test'},
      ),
    );
    await tester.pump(const Duration(milliseconds: 40));
    await tester.tap(find.byKey(const Key('osc1337-open-url-approve')));
    await tester.pumpAndSettle();
    expect(find.text('Could not open link'), findsOneWidget);
  });

  desktopTestWidgets(
    'OSC 1337 OpenURL requires active confirmation before opening',
    (tester) async {
      final fakeBindings = FakePtyBackend();
      final opened = <String>[];
      await _pumpShellScreen(
        tester,
        fakeBindings: fakeBindings,
        externalUrlOpener: (url) async => opened.add(url),
      );
      fakeBindings.enqueueEvent(
        1,
        const PtyEvent(
          kind: 'open_url_request',
          sessionId: '1',
          payload: <String, Object?>{
            'source': 'iterm1337',
            'url': 'https://example.test/phase29?prompt=visible',
          },
        ),
      );
      await tester.pump(const Duration(milliseconds: 40));

      expect(find.byKey(const Key('osc1337-open-url-dialog')), findsOneWidget);
      expect(find.text('Open terminal-requested URL?'), findsOneWidget);
      expect(
        find.textContaining('https://example.test/phase29?prompt=visible'),
        findsOneWidget,
      );
      expect(
        opened,
        isEmpty,
        reason: 'terminal output must never auto-open a URL',
      );

      await tester.tap(find.byKey(const Key('osc1337-open-url-approve')));
      await tester.pumpAndSettle();
      expect(opened, <String>['https://example.test/phase29?prompt=visible']);
    },
  );

  desktopTestWidgets(
    'OSC 1337 ReportVariable denies first and remembers future allow',
    (tester) async {
      final fakeBindings = FakePtyBackend();
      final localConfigRepository = _MemoryLocalTerminalConfigRepository(null);
      await _pumpShellScreen(
        tester,
        fakeBindings: fakeBindings,
        localConfigRepository: localConfigRepository,
      );
      fakeBindings.enqueueEvent(
        1,
        const PtyEvent(
          kind: 'shell_context',
          sessionId: '1',
          payload: <String, Object?>{
            'source': 'osc1337_current_dir',
            'cwd': '/product/report-variable',
          },
        ),
      );
      fakeBindings.enqueueEvent(
        1,
        const PtyEvent(
          kind: 'report_variable_request',
          sessionId: '1',
          payload: <String, Object?>{
            'source': 'iterm1337',
            'name': 'session.path',
            'value': '/native/stale',
          },
        ),
      );
      await tester.pump(const Duration(milliseconds: 40));

      expect(
        ascii.decode(fakeBindings.writes.last),
        '\x1b]1337;ReportVariable=\x07',
      );
      expect(
        find.byKey(const Key('osc1337-report-variable-dialog')),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('osc1337-report-variable-name')),
        findsOneWidget,
      );
      expect(find.text('session.path'), findsOneWidget);
      expect(find.textContaining('current request was denied'), findsOneWidget);

      await tester.tap(find.byKey(const Key('osc1337-report-variable-allow')));
      await tester.pumpAndSettle();
      expect(
        localConfigRepository
            .savedDocuments
            .last
            .hostActions
            .osc1337ReportVariables['session.path'],
        LocalTerminalReportVariablePolicy.allow,
      );

      fakeBindings.enqueueEvent(
        1,
        const PtyEvent(
          kind: 'report_variable_request',
          sessionId: '1',
          payload: <String, Object?>{
            'source': 'iterm1337',
            'name': 'session.path',
            'value': '/native/stale',
          },
        ),
      );
      await tester.pump(const Duration(milliseconds: 40));
      expect(
        ascii.decode(fakeBindings.writes.last),
        '\x1b]1337;ReportVariable=L3Byb2R1Y3QvcmVwb3J0LXZhcmlhYmxl\x07',
      );
      expect(
        find.byKey(const Key('osc1337-report-variable-dialog')),
        findsNothing,
      );
    },
  );

  desktopTestWidgets(
    'OSC 1337 ReportVariable remembered deny and unknown names stay silent',
    (tester) async {
      final fakeBindings = FakePtyBackend();
      await _pumpShellScreen(
        tester,
        fakeBindings: fakeBindings,
        localConfigRepository: _MemoryLocalTerminalConfigRepository(
          const LocalTerminalConfigDocument(
            hostActions: LocalTerminalHostActionsConfig(
              osc1337ReportVariables:
                  <String, LocalTerminalReportVariablePolicy>{
                    'session.hostname': LocalTerminalReportVariablePolicy.deny,
                  },
            ),
          ),
        ),
      );
      for (final name in <String>['session.hostname', 'session.environment']) {
        fakeBindings.enqueueEvent(
          1,
          PtyEvent(
            kind: 'report_variable_request',
            sessionId: '1',
            payload: <String, Object?>{
              'source': 'iterm1337',
              'name': name,
              'value': 'must-not-leak',
            },
          ),
        );
      }
      await tester.pump(const Duration(milliseconds: 40));

      final reportReplies = fakeBindings.writes
          .map(ascii.decode)
          .where((value) => value.contains('ReportVariable='))
          .toList(growable: false);
      expect(reportReplies, hasLength(2));
      expect(reportReplies, everyElement('\x1b]1337;ReportVariable=\x07'));
      expect(
        find.byKey(const Key('osc1337-report-variable-dialog')),
        findsNothing,
      );
    },
  );

  desktopTestWidgets(
    'OSC 1337 ReportVariable prompt cooldown prevents modal spam',
    (tester) async {
      final fakeBindings = FakePtyBackend();
      var now = DateTime.utc(2026, 7, 13, 12);
      await _pumpShellScreen(
        tester,
        fakeBindings: fakeBindings,
        clock: () => now,
      );

      void request(String name) {
        fakeBindings.enqueueEvent(
          1,
          PtyEvent(
            kind: 'report_variable_request',
            sessionId: '1',
            payload: <String, Object?>{
              'source': 'iterm1337',
              'name': name,
              'value': 'private-value',
            },
          ),
        );
      }

      request('session.path');
      await tester.pump(const Duration(milliseconds: 40));
      expect(
        find.byKey(const Key('osc1337-report-variable-dialog')),
        findsOneWidget,
      );
      final denyButton = tester.widget<FilledButton>(
        find.byKey(const Key('osc1337-report-variable-deny')),
      );
      expect(denyButton.autofocus, isTrue);
      await tester.tap(
        find.byKey(const Key('osc1337-report-variable-not-now')),
      );
      await tester.pumpAndSettle();

      request('session.hostname');
      await tester.pump(const Duration(milliseconds: 40));
      expect(
        find.byKey(const Key('osc1337-report-variable-dialog')),
        findsNothing,
      );
      expect(
        ascii.decode(fakeBindings.writes.last),
        '\x1b]1337;ReportVariable=\x07',
      );

      now = now.add(const Duration(seconds: 31));
      request('session.hostname');
      await tester.pump(const Duration(milliseconds: 40));
      expect(
        find.byKey(const Key('osc1337-report-variable-dialog')),
        findsOneWidget,
      );
    },
  );

  desktopTestWidgets(
    'OSC 1337 OpenURL denial and bursts never invoke the opener',
    (tester) async {
      final fakeBindings = FakePtyBackend();
      final opened = <String>[];
      await _pumpShellScreen(
        tester,
        fakeBindings: fakeBindings,
        externalUrlOpener: (url) async => opened.add(url),
      );
      for (final suffix in <String>['first', 'second']) {
        fakeBindings.enqueueEvent(
          1,
          PtyEvent(
            kind: 'open_url_request',
            sessionId: '1',
            payload: <String, Object?>{
              'source': 'iterm1337',
              'url': 'https://example.test/$suffix',
            },
          ),
        );
      }
      await tester.pump(const Duration(milliseconds: 40));

      expect(find.byKey(const Key('osc1337-open-url-dialog')), findsOneWidget);
      await tester.tap(find.byKey(const Key('osc1337-open-url-deny')));
      await tester.pumpAndSettle();
      expect(opened, isEmpty);
      expect(find.text('OSC 1337 Open URL blocked'), findsOneWidget);
    },
  );

  desktopTestWidgets('OSC 1337 OpenURL deny policy blocks without a dialog', (
    tester,
  ) async {
    final fakeBindings = FakePtyBackend();
    final opened = <String>[];
    await _pumpShellScreen(
      tester,
      fakeBindings: fakeBindings,
      localConfigRepository: _MemoryLocalTerminalConfigRepository(
        const LocalTerminalConfigDocument(
          hostActions: LocalTerminalHostActionsConfig(
            osc1337OpenUrl: LocalTerminalOpenUrlPolicy.disabled,
          ),
        ),
      ),
      externalUrlOpener: (url) async => opened.add(url),
    );
    fakeBindings.enqueueEvent(
      1,
      const PtyEvent(
        kind: 'open_url_request',
        sessionId: '1',
        payload: <String, Object?>{
          'source': 'iterm1337',
          'url': 'https://example.test/blocked',
        },
      ),
    );
    await tester.pump(const Duration(milliseconds: 40));

    expect(find.byKey(const Key('osc1337-open-url-dialog')), findsNothing);
    expect(opened, isEmpty);
    expect(find.text('OSC 1337 Open URL blocked by policy'), findsOneWidget);
  });

  desktopTestWidgets('OSC 1337 OpenURL ignores inactive and unsafe requests', (
    tester,
  ) async {
    final fakeBindings = FakePtyBackend();
    final opened = <String>[];
    await _pumpShellScreen(
      tester,
      fakeBindings: fakeBindings,
      externalUrlOpener: (url) async => opened.add(url),
    );
    await _tapTabContextMenuAction(tester, 'Split right');
    final container = ProviderScope.containerOf(
      tester.element(find.byType(ShellScreen)),
    );
    final state = container.read(sessionControllerProvider);
    final inactiveSessionId = state.tabs.single.effectivePanes
        .firstWhere((pane) => pane.sessionId != state.activeSessionId)
        .sessionId;
    fakeBindings.enqueueEvent(
      inactiveSessionId,
      PtyEvent(
        kind: 'open_url_request',
        sessionId: inactiveSessionId,
        payload: const <String, Object?>{
          'source': 'iterm1337',
          'url': 'https://example.test/inactive',
        },
      ),
    );
    container
        .read(terminalRuntimeControllerProvider)
        .refreshSession(inactiveSessionId);
    fakeBindings.enqueueEvent(
      state.activeSessionId!,
      PtyEvent(
        kind: 'open_url_request',
        sessionId: state.activeSessionId!,
        payload: const <String, Object?>{
          'source': 'iterm1337',
          'url': 'javascript:alert(1)',
        },
      ),
    );
    container
        .read(terminalRuntimeControllerProvider)
        .refreshSession(state.activeSessionId!);
    fakeBindings.enqueueEvent(
      state.activeSessionId!,
      PtyEvent(
        kind: 'open_url_request',
        sessionId: state.activeSessionId!,
        payload: const <String, Object?>{
          'source': 'iterm1337',
          'url': 'file://remote.example/path',
        },
      ),
    );
    container
        .read(terminalRuntimeControllerProvider)
        .refreshSession(state.activeSessionId!);
    await tester.pump(const Duration(milliseconds: 40));

    expect(find.byKey(const Key('osc1337-open-url-dialog')), findsNothing);
    expect(opened, isEmpty);
  });

  desktopTestWidgets(
    'OSC 8 file links without occurrence provenance are blocked',
    (tester) async {
      final fakeBindings = FakePtyBackend();

      await _pumpShellScreen(tester, fakeBindings: fakeBindings);
      fakeBindings.setFrame(1, const <String, Object?>{
        'rows': <Object?>[
          <String, Object?>{
            'index': 0,
            'text': 'open file',
            'style_runs': <Object?>[],
          },
        ],
        'cursor': <String, Object?>{'row': 0, 'col': 0, 'visible': true},
        'selection': null,
        'viewport_rows': 24,
        'viewport_cols': 80,
        'dirty_ranges': <Object?>[
          <String, Object?>{'start': 0, 'end': 1},
        ],
        'scrollback_offset': 0,
        'scrollback_max_offset': 0,
        'hyperlinks': <Object?>[
          <String, Object?>{
            'row': 0,
            'start_col': 5,
            'end_col': 9,
            'uri': 'file:///tmp/secret.txt',
          },
        ],
      });
      await tester.pump(const Duration(milliseconds: 40));

      final renderObject = tester.allRenderObjects
          .whereType<RenderTerminalViewport>()
          .last;
      final cellSize = renderObject.debugCellSize;
      final linkPosition = renderObject.localToGlobal(
        Offset(cellSize.width * 6, cellSize.height / 2),
      );
      final pointer = TestPointer(45, PointerDeviceKind.mouse);
      await tester.sendEventToBinding(pointer.down(linkPosition));
      await tester.pump();
      await tester.sendEventToBinding(pointer.up());
      await tester.pump(kDoubleTapTimeout);
      await tester.pumpAndSettle();

      expect(find.text('Open local file link?'), findsNothing);

      expect(find.text('Blocked file link'), findsOneWidget);
    },
  );

  desktopTestWidgets(
    'OSC 8 file links without provenance remain blocked in split panes',
    (tester) async {
      final fakeBindings = FakePtyBackend();

      await _pumpShellScreen(tester, fakeBindings: fakeBindings);
      await _tapTabContextMenuAction(tester, 'Split right');

      final container = ProviderScope.containerOf(
        tester.element(find.byType(ShellScreen)),
      );
      final splitState = container.read(sessionControllerProvider);
      final activeSessionId = splitState.activeSessionId!;
      final inactiveSessionId = splitState.tabs.single.effectivePanes
          .firstWhere((pane) => pane.sessionId != activeSessionId)
          .sessionId;

      fakeBindings.setFrame(inactiveSessionId, <String, Object?>{
        'rows': <Object?>[
          <String, Object?>{
            'index': 0,
            'text': 'open file',
            'style_runs': <Object?>[],
          },
        ],
        'cursor': <String, Object?>{'row': 0, 'col': 0, 'visible': true},
        'selection': null,
        'viewport_rows': 24,
        'viewport_cols': 80,
        'dirty_ranges': <Object?>[
          <String, Object?>{'start': 0, 'end': 1},
        ],
        'scrollback_offset': 0,
        'scrollback_max_offset': 0,
        'hyperlinks': <Object?>[
          <String, Object?>{
            'row': 0,
            'start_col': 5,
            'end_col': 9,
            'uri': 'file:///tmp/source-pane.txt',
          },
        ],
      });
      container
          .read(terminalRuntimeControllerProvider)
          .refreshSession(inactiveSessionId);
      await tester.pump(const Duration(milliseconds: 40));

      final renderObject = _renderTerminalViewportForPane(
        tester,
        inactiveSessionId,
      );
      final cellSize = renderObject.debugCellSize;
      final linkPosition = renderObject.localToGlobal(
        Offset(cellSize.width * 6, cellSize.height / 2),
      );
      final pointer = TestPointer(46, PointerDeviceKind.mouse);
      await tester.sendEventToBinding(pointer.down(linkPosition));
      await tester.pump();
      await tester.sendEventToBinding(pointer.up());
      await tester.pump(kDoubleTapTimeout);
      await tester.pumpAndSettle();

      expect(find.text('Open local file link?'), findsNothing);

      expect(find.text('Blocked file link'), findsOneWidget);
    },
  );

  desktopTestWidgets('OSC 1337 download requires Save before writing bytes', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1200, 900);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    final fakeBindings = FakePtyBackend();
    const selectedPath = '/chosen/saved-report.txt';
    final savedFiles = <String, Uint8List>{};
    const channel = MethodChannel('app/window_bridge');
    final calls = <MethodCall>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, (
      call,
    ) async {
      calls.add(call);
      return call.method == 'chooseFileDownloadLocation' ? selectedPath : null;
    });
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        channel,
        null,
      ),
    );

    await _pumpShellScreen(
      tester,
      fakeBindings: fakeBindings,
      desktopNotifications: true,
      fileDownloadWriter: (path, bytes) async {
        savedFiles[path] = Uint8List.fromList(bytes);
      },
    );
    fakeBindings.fileDownloads[('1', 7)] = Uint8List.fromList(
      utf8.encode('hello'),
    );
    fakeBindings.enqueueEvent(
      1,
      const PtyEvent(
        kind: 'file_download',
        sessionId: '1',
        payload: <String, Object?>{
          'source': 'iterm1337',
          'transferId': '7',
          'filename': 'report.txt',
          'size': 5,
        },
      ),
    );
    await tester.pump(const Duration(milliseconds: 40));
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('Received report.txt (5 B)'), findsOneWidget);
    expect(savedFiles, isEmpty);
    await tester.tap(find.byKey(const Key('osc1337-file-download-save-7')));
    await tester.pump();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(utf8.decode(savedFiles[selectedPath]!), 'hello');
    expect(fakeBindings.takenFileDownloads, <(String, int)>[('1', 7)]);
    expect(fakeBindings.discardedFileDownloads, isEmpty);
    expect(
      calls
          .where((call) => call.method == 'chooseFileDownloadLocation')
          .single
          .arguments,
      <String, Object?>{'suggestedName': 'report.txt'},
    );
    expect(find.text('Saved report.txt'), findsOneWidget);
  });

  desktopTestWidgets(
    'ZMODEM receive requires a folder and exposes progress/cancel',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(1200, 900);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      final fakeBindings = FakePtyBackend();
      const channel = MethodChannel('app/window_bridge');
      final bridgeCalls = <MethodCall>[];
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, (
        call,
      ) async {
        bridgeCalls.add(call);
        return call.method == 'chooseZmodemReceiveDirectory'
            ? '/chosen/downloads'
            : null;
      });
      addTearDown(
        () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          channel,
          null,
        ),
      );

      await _pumpShellScreen(tester, fakeBindings: fakeBindings);
      final container = ProviderScope.containerOf(
        tester.element(find.byType(ShellScreen)),
      );
      final runtime = container.read(terminalRuntimeControllerProvider);
      fakeBindings.enqueueEvent(
        '1',
        const PtyEvent(
          kind: 'zmodem_detected',
          sessionId: '1',
          payload: <String, Object?>{
            'source': 'zmodem',
            'transferId': '41',
            'direction': 'receive',
          },
        ),
      );
      fakeBindings.enqueueEvent(
        '1',
        const PtyEvent(
          kind: 'zmodem_file_offer',
          sessionId: '1',
          payload: <String, Object?>{
            'source': 'zmodem',
            'transferId': '41',
            'direction': 'receive',
            'filename': 'report.bin',
            'size': null,
          },
        ),
      );
      runtime.refreshSession('1');
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      expect(
        bridgeCalls.where(
          (call) => call.method == 'chooseZmodemReceiveDirectory',
        ),
        hasLength(1),
      );
      expect(
        fakeBindings.jsonRequests.lastWhere(
          (request) => request['kind'] == 'terminal.zmodem.accept_receive',
        ),
        <String, Object?>{
          'kind': 'terminal.zmodem.accept_receive',
          'transferId': '41',
          'destination': '/chosen/downloads',
        },
      );
      expect(
        find.byKey(const Key('shell-zmodem-transfer-detail')),
        findsOneWidget,
      );
      expect(find.textContaining('unknown size'), findsOneWidget);
      final writesBeforeBlockedInput = fakeBindings.writes.length;
      runtime.sendInput('1', Uint8List.fromList(const <int>[0x41]));
      expect(fakeBindings.writes, hasLength(writesBeforeBlockedInput));

      fakeBindings.enqueueEvent(
        '1',
        const PtyEvent(
          kind: 'zmodem_progress',
          sessionId: '1',
          payload: <String, Object?>{
            'source': 'zmodem',
            'transferId': '41',
            'direction': 'receive',
            'bytesTransferred': 512,
            'totalBytes': 1024,
          },
        ),
      );
      runtime.refreshSession('1');
      await tester.pump(const Duration(milliseconds: 100));

      expect(find.textContaining('512 B / 1.0 KB'), findsOneWidget);
      expect(
        tester
            .widget<LinearProgressIndicator>(
              find.byKey(const Key('shell-zmodem-transfer-progress')),
            )
            .value,
        0.5,
      );
      final progressSemantics = tester.getSemantics(
        find.byKey(const Key('shell-zmodem-transfer-progress')),
      );
      expect(progressSemantics.label, 'ZMODEM progress');
      expect(progressSemantics.value, '50 percent');
      expect(progressSemantics.flagsCollection.isLiveRegion, isFalse);

      await tester.tap(find.byKey(const Key('shell-zmodem-transfer-cancel')));
      await tester.pump();
      expect(
        fakeBindings.jsonRequests.lastWhere(
          (request) => request['kind'] == 'terminal.zmodem.cancel',
        ),
        <String, Object?>{'kind': 'terminal.zmodem.cancel', 'transferId': '41'},
      );
      expect(find.text('Cancelling…'), findsOneWidget);
      expect(
        tester
            .widget<TextButton>(
              find.byKey(const Key('shell-zmodem-transfer-cancel')),
            )
            .onPressed,
        isNull,
      );
      final requestsAfterFirstCancel = fakeBindings.jsonRequests.length;
      await tester.tap(
        find.byKey(const Key('shell-zmodem-transfer-cancel')),
        warnIfMissed: false,
      );
      await tester.pump();
      expect(fakeBindings.jsonRequests, hasLength(requestsAfterFirstCancel));
      fakeBindings.enqueueEvent(
        '1',
        const PtyEvent(
          kind: 'zmodem_cancelled',
          sessionId: '1',
          payload: <String, Object?>{'source': 'zmodem', 'transferId': '41'},
        ),
      );
      runtime.refreshSession('1');
      await tester.pump(const Duration(milliseconds: 100));

      expect(
        find.byKey(const Key('shell-zmodem-transfer-detail')),
        findsNothing,
      );
      expect(find.text('ZMODEM transfer cancelled'), findsOneWidget);
    },
  );

  desktopTestWidgets(
    'ZMODEM does not open a picker for a transfer ended in the same poll',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(1200, 900);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      final fakeBindings = FakePtyBackend();
      const channel = MethodChannel('app/window_bridge');
      final bridgeCalls = <MethodCall>[];
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, (
        call,
      ) async {
        bridgeCalls.add(call);
        return call.method == 'chooseZmodemReceiveDirectory'
            ? '/chosen/downloads'
            : null;
      });
      addTearDown(
        () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          channel,
          null,
        ),
      );

      await _pumpShellScreen(tester, fakeBindings: fakeBindings);
      final container = ProviderScope.containerOf(
        tester.element(find.byType(ShellScreen)),
      );
      final runtime = container.read(terminalRuntimeControllerProvider);
      fakeBindings.jsonRequests.clear();
      fakeBindings.enqueueEvent(
        '1',
        const PtyEvent(
          kind: 'zmodem_file_offer',
          sessionId: '1',
          payload: <String, Object?>{
            'source': 'zmodem',
            'transferId': '42',
            'direction': 'receive',
            'filename': 'already-ended.bin',
            'size': 8,
          },
        ),
      );
      fakeBindings.enqueueEvent(
        '1',
        const PtyEvent(
          kind: 'zmodem_cancelled',
          sessionId: '1',
          payload: <String, Object?>{'source': 'zmodem', 'transferId': '42'},
        ),
      );

      runtime.refreshSession('1');
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      expect(runtime.isZmodemTransferActive('1'), isFalse);
      expect(
        bridgeCalls.where(
          (call) => call.method == 'chooseZmodemReceiveDirectory',
        ),
        isEmpty,
      );
      expect(
        fakeBindings.jsonRequests.where(
          (request) => request['kind'] == 'terminal.zmodem.accept_receive',
        ),
        isEmpty,
      );
      expect(
        find.byKey(const Key('shell-zmodem-transfer-detail')),
        findsNothing,
      );
    },
  );

  desktopTestWidgets(
    'ZMODEM deferred write failure persists and suppresses same-poll success',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(1200, 900);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      final fakeBindings = FakePtyBackend();

      await _pumpShellScreen(tester, fakeBindings: fakeBindings);
      final container = ProviderScope.containerOf(
        tester.element(find.byType(ShellScreen)),
      );
      final runtime = container.read(terminalRuntimeControllerProvider);
      fakeBindings.enqueueEvent(
        '1',
        const PtyEvent(
          kind: 'zmodem_detected',
          sessionId: '1',
          payload: <String, Object?>{
            'source': 'zmodem',
            'transferId': '43',
            'direction': 'receive',
          },
        ),
      );
      fakeBindings.enqueueEvent(
        '1',
        const PtyEvent(
          kind: 'zmodem_deferred_write_failed',
          sessionId: '1',
          payload: <String, Object?>{
            'source': 'zmodem',
            'reason': 'io_error',
            'queuedChunks': 3,
            'queuedBytes': 12,
            'completedChunks': 1,
            'completedBytes': 4,
          },
        ),
      );
      fakeBindings.enqueueEvent(
        '1',
        const PtyEvent(
          kind: 'zmodem_completed',
          sessionId: '1',
          payload: <String, Object?>{
            'source': 'zmodem',
            'transferId': '43',
            'direction': 'receive',
          },
        ),
      );

      runtime.refreshSession('1');
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      expect(find.byKey(const Key('shell-runtime-error')), findsOneWidget);
      expect(
        find.textContaining('8 bytes in 2 queued writes were not confirmed'),
        findsNothing,
      );
      await tester.tap(find.byKey(const Key('shell-runtime-error-details')));
      await tester.pumpAndSettle();
      expect(
        find.textContaining('8 bytes in 2 queued writes were not confirmed'),
        findsOneWidget,
      );
      Navigator.of(tester.element(find.byType(AlertDialog))).pop();
      await tester.pumpAndSettle();
      expect(find.text('ZMODEM receive completed'), findsNothing);
      expect(
        container.read(sessionControllerProvider).lastError,
        contains('The terminal connection was closed'),
      );

      await tester.pump(const Duration(seconds: 5));
      expect(find.byKey(const Key('shell-runtime-error')), findsOneWidget);
    },
  );

  desktopTestWidgets(
    'ZMODEM ignores an ended picker request before authorizing a new transfer',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(1200, 900);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      final fakeBindings = FakePtyBackend();
      const channel = MethodChannel('app/window_bridge');
      final firstPicker = Completer<String?>();
      var pickerCalls = 0;
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, (
        call,
      ) {
        if (call.method != 'chooseZmodemReceiveDirectory') {
          return Future<Object?>.value();
        }
        pickerCalls += 1;
        return pickerCalls == 1
            ? firstPicker.future
            : Future<Object?>.value('/current/downloads');
      });
      addTearDown(
        () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          channel,
          null,
        ),
      );

      await _pumpShellScreen(tester, fakeBindings: fakeBindings);
      final container = ProviderScope.containerOf(
        tester.element(find.byType(ShellScreen)),
      );
      final runtime = container.read(terminalRuntimeControllerProvider);
      fakeBindings.jsonRequests.clear();
      fakeBindings.enqueueEvent(
        '1',
        const PtyEvent(
          kind: 'zmodem_file_offer',
          sessionId: '1',
          payload: <String, Object?>{
            'source': 'zmodem',
            'transferId': '44',
            'direction': 'receive',
            'filename': 'ended.bin',
            'size': 8,
          },
        ),
      );
      runtime.refreshSession('1');
      await tester.pump();
      expect(pickerCalls, 1);

      fakeBindings.enqueueEvent(
        '1',
        const PtyEvent(
          kind: 'zmodem_cancelled',
          sessionId: '1',
          payload: <String, Object?>{'source': 'zmodem', 'transferId': '44'},
        ),
      );
      fakeBindings.enqueueEvent(
        '1',
        const PtyEvent(
          kind: 'zmodem_file_offer',
          sessionId: '1',
          payload: <String, Object?>{
            'source': 'zmodem',
            'transferId': '45',
            'direction': 'receive',
            'filename': 'current.bin',
            'size': 16,
          },
        ),
      );
      runtime.refreshSession('1');
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      expect(pickerCalls, 1);
      expect(
        find.textContaining('previous ZMODEM file picker is still open'),
        findsWidgets,
      );
      expect(
        find.byKey(const Key('shell-zmodem-transfer-retry')),
        findsOneWidget,
      );

      firstPicker.complete('/stale/downloads');
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      expect(
        fakeBindings.jsonRequests.where(
          (request) => request['kind'] == 'terminal.zmodem.accept_receive',
        ),
        isEmpty,
      );
      expect(
        find.text(
          'ZMODEM transfer already ended; the picker result was not used.',
        ),
        findsWidgets,
      );

      await tester.tap(find.byKey(const Key('shell-zmodem-transfer-retry')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      expect(pickerCalls, 2);
      expect(
        fakeBindings.jsonRequests
            .where(
              (request) => request['kind'] == 'terminal.zmodem.accept_receive',
            )
            .single,
        <String, Object?>{
          'kind': 'terminal.zmodem.accept_receive',
          'transferId': '45',
          'destination': '/current/downloads',
        },
      );
    },
  );

  desktopTestWidgets(
    'ZMODEM rejects bidi filenames before display or receive authorization',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(1200, 900);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      final fakeBindings = FakePtyBackend();
      const channel = MethodChannel('app/window_bridge');
      final bridgeCalls = <MethodCall>[];
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, (
        call,
      ) async {
        bridgeCalls.add(call);
        return call.method == 'chooseZmodemReceiveDirectory'
            ? '/chosen/downloads'
            : null;
      });
      addTearDown(
        () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          channel,
          null,
        ),
      );

      await _pumpShellScreen(tester, fakeBindings: fakeBindings);
      final container = ProviderScope.containerOf(
        tester.element(find.byType(ShellScreen)),
      );
      final runtime = container.read(terminalRuntimeControllerProvider);
      fakeBindings.jsonRequests.clear();

      fakeBindings.enqueueEvent(
        '1',
        const PtyEvent(
          kind: 'zmodem_file_offer',
          sessionId: '1',
          payload: <String, Object?>{
            'source': 'zmodem',
            'transferId': '52',
            'direction': 'receive',
            'filename': 'invoice\u202Egpj.exe',
            'size': 1024,
          },
        ),
      );
      runtime.refreshSession('1');
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      expect(runtime.isZmodemTransferActive('1'), isFalse);
      expect(
        find.byKey(const Key('shell-zmodem-transfer-detail')),
        findsNothing,
      );
      expect(find.textContaining('invoice'), findsNothing);
      expect(
        bridgeCalls.where(
          (call) => call.method == 'chooseZmodemReceiveDirectory',
        ),
        isEmpty,
      );
      expect(
        fakeBindings.jsonRequests.where(
          (request) => request['kind'] == 'terminal.zmodem.accept_receive',
        ),
        isEmpty,
      );

      const unicodeFilename = '发票-東京-😀.jpg';
      fakeBindings.enqueueEvent(
        '1',
        const PtyEvent(
          kind: 'zmodem_file_offer',
          sessionId: '1',
          payload: <String, Object?>{
            'source': 'zmodem',
            'transferId': '52',
            'direction': 'receive',
            'filename': unicodeFilename,
            'size': 1024,
          },
        ),
      );
      runtime.refreshSession('1');
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      expect(runtime.isZmodemTransferActive('1'), isTrue);
      expect(find.textContaining(unicodeFilename), findsOneWidget);
      expect(
        bridgeCalls.where(
          (call) => call.method == 'chooseZmodemReceiveDirectory',
        ),
        hasLength(1),
      );
      expect(
        fakeBindings.jsonRequests
            .where(
              (request) => request['kind'] == 'terminal.zmodem.accept_receive',
            )
            .single,
        <String, Object?>{
          'kind': 'terminal.zmodem.accept_receive',
          'transferId': '52',
          'destination': '/chosen/downloads',
        },
      );
    },
  );

  desktopTestWidgets(
    'ZMODEM rejects 257 selected files without authorizing a truncated batch',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(1200, 900);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      final fakeBindings = FakePtyBackend();
      const channel = MethodChannel('app/window_bridge');
      final selected = List<String>.generate(
        257,
        (index) => '/tmp/file-$index.bin',
        growable: false,
      );
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        channel,
        (call) async =>
            call.method == 'chooseZmodemSendFiles' ? selected : null,
      );
      addTearDown(
        () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          channel,
          null,
        ),
      );

      await _pumpShellScreen(tester, fakeBindings: fakeBindings);
      final container = ProviderScope.containerOf(
        tester.element(find.byType(ShellScreen)),
      );
      final runtime = container.read(terminalRuntimeControllerProvider);
      fakeBindings.jsonRequests.clear();
      fakeBindings.enqueueEvent(
        '1',
        const PtyEvent(
          kind: 'zmodem_detected',
          sessionId: '1',
          payload: <String, Object?>{
            'source': 'zmodem',
            'transferId': '60',
            'direction': 'send',
          },
        ),
      );
      runtime.refreshSession('1');
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      expect(find.textContaining('at most 256 files'), findsWidgets);
      expect(
        fakeBindings.jsonRequests.where(
          (request) => request['kind'] == 'terminal.zmodem.accept_send',
        ),
        isEmpty,
      );
      expect(
        find.byKey(const Key('shell-zmodem-transfer-retry')),
        findsOneWidget,
      );
    },
  );

  desktopTestWidgets(
    'ZMODEM gap survivor exposes recovery without prior transfer UI state',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(1200, 900);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      final fakeBindings = FakePtyBackend()..zmodemCancelActiveOutcome = 'idle';
      await _pumpShellScreen(tester, fakeBindings: fakeBindings);
      final container = ProviderScope.containerOf(
        tester.element(find.byType(ShellScreen)),
      );
      final runtime = container.read(terminalRuntimeControllerProvider);

      fakeBindings.enqueueEvent(
        '1',
        PtyRuntimeEventGapDiagnostic(
          sessionId: '1',
          expectedSequence: 2,
          nextSequence: 6,
          droppedCount: 4,
          survivingEventCount: 1,
        ),
      );
      fakeBindings.enqueueEvent(
        '1',
        const PtyEvent(
          kind: 'zmodem_failed',
          sessionId: '1',
          payload: <String, Object?>{
            'source': 'zmodem',
            'transferId': '60',
            'direction': 'receive',
            'reason': 'publish_failed',
            'recoverablePartialName': '.complete.ianvs-part',
            'stagingPreserved': true,
            'recoveryToken': '00112233445566778899aabbccddeeff',
          },
        ),
      );
      runtime.refreshSession('1');
      await tester.pump();
      await tester.pump();

      expect(find.byKey(const Key('shell-zmodem-recovery')), findsOneWidget);
      expect(
        find.textContaining('Complete file preserved as .complete.ianvs-part'),
        findsOneWidget,
      );
    },
  );

  desktopTestWidgets(
    'Old publish recovery does not hide the current gap reconciliation UI',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(1200, 900);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      final fakeBindings = FakePtyBackend()
        ..zmodemCancelActiveOutcome = 'cancelled';
      await _pumpShellScreen(tester, fakeBindings: fakeBindings);
      final container = ProviderScope.containerOf(
        tester.element(find.byType(ShellScreen)),
      );
      final runtime = container.read(terminalRuntimeControllerProvider);

      fakeBindings.enqueueEvent(
        '1',
        PtyRuntimeEventGapDiagnostic(
          sessionId: '1',
          expectedSequence: 2,
          nextSequence: 5,
          droppedCount: 1,
          survivingEventCount: 2,
        ),
      );
      fakeBindings.enqueueEvent(
        '1',
        const PtyEvent(
          kind: 'zmodem_failed',
          sessionId: '1',
          payload: <String, Object?>{
            'source': 'zmodem',
            'transferId': '71',
            'direction': 'receive',
            'reason': 'publish_failed',
            'recoverablePartialName': '.complete.ianvs-part',
            'stagingPreserved': true,
            'recoveryToken': '00112233445566778899aabbccddeeff',
          },
        ),
      );
      fakeBindings.enqueueEvent(
        '1',
        const PtyEvent(
          kind: 'zmodem_detected',
          sessionId: '1',
          payload: <String, Object?>{
            'source': 'zmodem',
            'transferId': '72',
            'direction': 'receive',
          },
        ),
      );
      runtime.refreshSession('1');
      await tester.pump();
      await tester.pump();

      expect(runtime.isZmodemTransferActive('1'), isTrue);
      expect(find.textContaining('Transfer state lost'), findsOneWidget);
      expect(find.byKey(const Key('shell-zmodem-recovery')), findsOneWidget);
      expect(
        find.textContaining('Complete file preserved as .complete.ianvs-part'),
        findsOneWidget,
      );

      fakeBindings.enqueueEvent(
        '1',
        const PtyEvent(
          kind: 'zmodem_cancelled',
          sessionId: '1',
          payload: <String, Object?>{
            'source': 'zmodem',
            'transferId': '72',
            'direction': 'receive',
          },
        ),
      );
      runtime.refreshSession('1');
      await tester.pump();
      await tester.pump();

      expect(runtime.isZmodemTransferActive('1'), isFalse);
      expect(find.textContaining('Transfer state lost'), findsNothing);
      expect(find.byKey(const Key('shell-zmodem-recovery')), findsOneWidget);
    },
  );

  desktopTestWidgets(
    'Old terminal does not hide a successor drain reconciliation UI',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(1200, 900);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      final fakeBindings = FakePtyBackend()
        ..zmodemCancelActiveOutcome = 'cancelled';
      await _pumpShellScreen(tester, fakeBindings: fakeBindings);
      final container = ProviderScope.containerOf(
        tester.element(find.byType(ShellScreen)),
      );
      final runtime = container.read(terminalRuntimeControllerProvider);

      fakeBindings.enqueueEvent(
        '1',
        const PtyEvent(
          kind: 'zmodem_detected',
          sessionId: '1',
          payload: <String, Object?>{
            'source': 'zmodem',
            'transferId': '71',
            'direction': 'receive',
          },
        ),
      );
      runtime.refreshSession('1');
      await tester.pump();

      fakeBindings.enqueueEvent(
        '1',
        PtyRuntimeEventGapDiagnostic(
          sessionId: '1',
          expectedSequence: 3,
          nextSequence: 6,
          droppedCount: 1,
          survivingEventCount: 2,
        ),
      );
      fakeBindings.enqueueEvent(
        '1',
        const PtyEvent(
          kind: 'zmodem_completed',
          sessionId: '1',
          payload: <String, Object?>{
            'source': 'zmodem',
            'transferId': '71',
            'direction': 'receive',
          },
        ),
      );
      fakeBindings.enqueueEvent(
        '1',
        const PtyEvent(
          kind: 'zmodem_detected',
          sessionId: '1',
          payload: <String, Object?>{
            'source': 'zmodem',
            'transferId': '72',
            'direction': 'receive',
          },
        ),
      );
      runtime.refreshSession('1');
      await tester.pump();
      await tester.pump();

      expect(runtime.isZmodemTransferActive('1'), isTrue);
      expect(find.textContaining('Transfer state lost'), findsOneWidget);

      fakeBindings.enqueueEvent(
        '1',
        const PtyEvent(
          kind: 'zmodem_cancelled',
          sessionId: '1',
          payload: <String, Object?>{
            'source': 'zmodem',
            'transferId': '72',
            'direction': 'receive',
          },
        ),
      );
      runtime.refreshSession('1');
      await tester.pump();
      await tester.pump();

      expect(runtime.isZmodemTransferActive('1'), isFalse);
      expect(find.textContaining('Transfer state lost'), findsNothing);
    },
  );

  desktopTestWidgets(
    'First-batch ZMODEM gap survivor exposes transfer UI and pauses input',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(1200, 900);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      final fakeBindings = FakePtyBackend()
        ..zmodemResponses['terminal.zmodem.cancel_active'] = false;
      await _pumpShellScreen(tester, fakeBindings: fakeBindings);
      final container = ProviderScope.containerOf(
        tester.element(find.byType(ShellScreen)),
      );
      final runtime = container.read(terminalRuntimeControllerProvider);
      fakeBindings.jsonRequests.clear();

      fakeBindings.enqueueEvent(
        '1',
        PtyRuntimeEventGapDiagnostic(
          sessionId: '1',
          expectedSequence: 2,
          nextSequence: 4,
          droppedCount: 1,
          survivingEventCount: 1,
        ),
      );
      fakeBindings.enqueueEvent(
        '1',
        const PtyEvent(
          kind: 'zmodem_detected',
          sessionId: '1',
          payload: <String, Object?>{
            'source': 'zmodem',
            'transferId': '61',
            'direction': 'send',
          },
        ),
      );
      runtime.refreshSession('1');
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      expect(runtime.activeZmodemTransferIdFor('1'), '61');
      expect(find.byKey(const Key('shell-zmodem-transfer-61')), findsOneWidget);
      expect(find.textContaining('terminal input paused'), findsOneWidget);
      expect(
        find.byKey(const Key('shell-zmodem-transfer-cancel')),
        findsOneWidget,
      );
      expect(
        fakeBindings.jsonRequests
            .where((request) => request['kind'] != 'terminal.command_blocks')
            .single,
        <String, Object?>{'kind': 'terminal.zmodem.cancel_active'},
      );
    },
  );

  desktopTestWidgets(
    'First-batch ZMODEM gap without survivors exposes cancellation recovery',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(1200, 900);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      final fakeBindings = FakePtyBackend()
        ..zmodemResponses['terminal.zmodem.cancel'] = false
        ..zmodemResponses['terminal.zmodem.cancel_active'] = false;
      await _pumpShellScreen(tester, fakeBindings: fakeBindings);
      final container = ProviderScope.containerOf(
        tester.element(find.byType(ShellScreen)),
      );
      final runtime = container.read(terminalRuntimeControllerProvider);
      fakeBindings.jsonRequests.clear();

      fakeBindings.enqueueEvent(
        '1',
        PtyRuntimeEventGapDiagnostic(
          sessionId: '1',
          expectedSequence: 2,
          nextSequence: 5,
          droppedCount: 3,
          survivingEventCount: 0,
        ),
      );
      runtime.refreshSession('1');
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      expect(runtime.isZmodemTransferActive('1'), isTrue);
      expect(find.textContaining('Transfer state lost'), findsOneWidget);
      expect(
        find.byKey(const Key('shell-zmodem-transfer-cancel')),
        findsOneWidget,
      );

      fakeBindings.zmodemResponses['terminal.zmodem.cancel_active'] = true;
      await tester.tap(find.byKey(const Key('shell-zmodem-transfer-cancel')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      expect(runtime.isZmodemTransferActive('1'), isTrue);
      fakeBindings.enqueueEvent(
        '1',
        const PtyEvent(
          kind: 'zmodem_cancelled',
          sessionId: '1',
          payload: <String, Object?>{
            'source': 'zmodem',
            'transferId': '18446744073709551615',
          },
        ),
      );
      runtime.refreshSession('1');
      await tester.pump();
      expect(runtime.isZmodemTransferActive('1'), isFalse);
      expect(find.textContaining('Transfer state lost'), findsNothing);
    },
  );

  desktopTestWidgets(
    'Cancel during native drain preserves the completed result',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(1200, 900);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      final fakeBindings = FakePtyBackend()
        ..zmodemResponses['terminal.zmodem.cancel'] = false
        ..zmodemCancelActiveOutcome = 'draining';
      await _pumpShellScreen(tester, fakeBindings: fakeBindings);
      final container = ProviderScope.containerOf(
        tester.element(find.byType(ShellScreen)),
      );
      final runtime = container.read(terminalRuntimeControllerProvider);

      fakeBindings.enqueueEvent(
        '1',
        const PtyEvent(
          kind: 'zmodem_started',
          sessionId: '1',
          payload: <String, Object?>{
            'source': 'zmodem',
            'transferId': '62',
            'direction': 'receive',
            'fileCount': 1,
            'totalBytes': 3,
          },
        ),
      );
      runtime.refreshSession('1');
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      await tester.tap(find.byKey(const Key('shell-zmodem-transfer-cancel')));
      await tester.pump();

      fakeBindings.enqueueEvent(
        '1',
        const PtyEvent(
          kind: 'zmodem_completed',
          sessionId: '1',
          payload: <String, Object?>{
            'source': 'zmodem',
            'transferId': '62',
            'direction': 'receive',
          },
        ),
      );
      runtime.refreshSession('1');
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      expect(find.text('ZMODEM receive completed'), findsOneWidget);
      expect(find.text('ZMODEM transfer cancelled'), findsNothing);
    },
  );

  desktopTestWidgets(
    'Inactive ZMODEM result is shown when its session is activated',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(1200, 900);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      final fakeBindings = FakePtyBackend();
      final notifications = <Map<String, String?>>[];
      await _pumpShellScreen(
        tester,
        fakeBindings: fakeBindings,
        notificationSender:
            ({required title, body, identifier, expiresAfterMs}) async {
              notifications.add({
                'title': title,
                'body': body,
                'identifier': identifier,
              });
            },
      );
      final container = ProviderScope.containerOf(
        tester.element(find.byType(ShellScreen)),
      );
      final runtime = container.read(terminalRuntimeControllerProvider);
      final sessions = container.read(sessionControllerProvider.notifier);

      fakeBindings.enqueueEvent(
        '1',
        const PtyEvent(
          kind: 'zmodem_started',
          sessionId: '1',
          payload: <String, Object?>{
            'source': 'zmodem',
            'transferId': '63',
            'direction': 'receive',
          },
        ),
      );
      runtime.refreshSession('1');
      await tester.pump();
      sessions.createSession(defaultTerminalProfile());
      await tester.pump();

      fakeBindings.enqueueEvent(
        '1',
        const PtyEvent(
          kind: 'zmodem_completed',
          sessionId: '1',
          payload: <String, Object?>{
            'source': 'zmodem',
            'transferId': '63',
            'direction': 'receive',
          },
        ),
      );
      runtime.refreshSession('1');
      await tester.pump();
      expect(find.text('ZMODEM receive completed'), findsNothing);
      expect(
        notifications.where(
          (notification) =>
              notification['identifier'] == 'ianvs-terminal.zmodem.1' &&
              notification['body'] == 'ZMODEM receive completed',
        ),
        hasLength(1),
      );

      sessions.activateSession('1');
      await tester.pump();
      await tester.pump();
      expect(find.text('ZMODEM receive completed'), findsOneWidget);
    },
  );

  desktopTestWidgets(
    'Inactive ZMODEM authorization is cancelled and notified',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(1200, 900);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      final fakeBindings = FakePtyBackend();
      final notifications = <Map<String, String?>>[];
      await _pumpShellScreen(
        tester,
        fakeBindings: fakeBindings,
        notificationSender:
            ({required title, body, identifier, expiresAfterMs}) async {
              notifications.add({
                'title': title,
                'body': body,
                'identifier': identifier,
              });
            },
      );
      final container = ProviderScope.containerOf(
        tester.element(find.byType(ShellScreen)),
      );
      final runtime = container.read(terminalRuntimeControllerProvider);
      container
          .read(sessionControllerProvider.notifier)
          .createSession(defaultTerminalProfile());
      await tester.pump();
      fakeBindings.jsonRequests.clear();

      fakeBindings.enqueueEvent(
        '1',
        const PtyEvent(
          kind: 'zmodem_detected',
          sessionId: '1',
          payload: <String, Object?>{
            'source': 'zmodem',
            'transferId': '64',
            'direction': 'send',
          },
        ),
      );
      runtime.refreshSession('1');
      await tester.pump();
      await tester.pump();

      expect(fakeBindings.jsonRequests.single, <String, Object?>{
        'kind': 'terminal.zmodem.cancel',
        'transferId': '64',
      });
      expect(
        notifications.where(
          (notification) =>
              notification['identifier'] == 'ianvs-terminal.zmodem.1' &&
              notification['title']!.startsWith('ZMODEM request cancelled') &&
              notification['body']!.contains('pane is inactive'),
        ),
        hasLength(1),
      );
    },
  );

  desktopTestWidgets(
    'Inactive ZMODEM reconciliation marks output and notifies attention',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(1200, 900);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      final fakeBindings = FakePtyBackend()
        ..zmodemCancelActiveOutcome = 'draining';
      final notifications = <Map<String, String?>>[];
      await _pumpShellScreen(
        tester,
        fakeBindings: fakeBindings,
        notificationSender:
            ({required title, body, identifier, expiresAfterMs}) async {
              notifications.add({
                'title': title,
                'body': body,
                'identifier': identifier,
              });
            },
      );
      final container = ProviderScope.containerOf(
        tester.element(find.byType(ShellScreen)),
      );
      final runtime = container.read(terminalRuntimeControllerProvider);
      container
          .read(sessionControllerProvider.notifier)
          .createSession(defaultTerminalProfile());
      await tester.pump();

      fakeBindings.enqueueEvent(
        '1',
        PtyRuntimeEventGapDiagnostic(
          sessionId: '1',
          expectedSequence: 2,
          nextSequence: 5,
          droppedCount: 3,
          survivingEventCount: 0,
        ),
      );
      runtime.refreshSession('1');
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      expect(find.byKey(const Key('shell-tab-new-output-1')), findsOneWidget);
      expect(
        notifications.where(
          (notification) =>
              notification['identifier'] == 'ianvs-terminal.zmodem.1' &&
              notification['title']!.startsWith(
                'ZMODEM transfer needs attention',
              ) &&
              notification['body']!.contains('Transfer state was lost'),
        ),
        hasLength(1),
      );
    },
  );

  desktopTestWidgets(
    'Inactive preserved ZMODEM receive marks output and notifies attention',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(1200, 900);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      final fakeBindings = FakePtyBackend();
      final notifications = <Map<String, String?>>[];
      await _pumpShellScreen(
        tester,
        fakeBindings: fakeBindings,
        notificationSender:
            ({required title, body, identifier, expiresAfterMs}) async {
              notifications.add({
                'title': title,
                'body': body,
                'identifier': identifier,
              });
            },
      );
      final container = ProviderScope.containerOf(
        tester.element(find.byType(ShellScreen)),
      );
      final runtime = container.read(terminalRuntimeControllerProvider);
      container
          .read(sessionControllerProvider.notifier)
          .createSession(defaultTerminalProfile());
      await tester.pump();

      fakeBindings.enqueueEvent(
        '1',
        const PtyEvent(
          kind: 'zmodem_failed',
          sessionId: '1',
          payload: <String, Object?>{
            'source': 'zmodem',
            'transferId': '65',
            'direction': 'receive',
            'reason': 'publish_failed',
            'recoverablePartialName': '.inactive.ianvs-part',
            'stagingPreserved': true,
            'recoveryToken': '11223344556677889900aabbccddeeff',
          },
        ),
      );
      runtime.refreshSession('1');
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      expect(find.byKey(const Key('shell-tab-new-output-1')), findsOneWidget);
      expect(
        notifications.where(
          (notification) =>
              notification['identifier'] == 'ianvs-terminal.zmodem.1' &&
              notification['title']!.startsWith('ZMODEM file preserved') &&
              notification['body']!.contains('complete file was preserved'),
        ),
        hasLength(1),
      );
    },
  );

  desktopTestWidgets(
    'Fallback ZMODEM recovery identifies its inactive source session',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(1200, 900);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      final fakeBindings = FakePtyBackend();
      await _pumpShellScreen(tester, fakeBindings: fakeBindings);
      final container = ProviderScope.containerOf(
        tester.element(find.byType(ShellScreen)),
      );
      final runtime = container.read(terminalRuntimeControllerProvider);
      container
          .read(sessionControllerProvider.notifier)
          .createSession(defaultTerminalProfile());
      await tester.pump();

      fakeBindings.enqueueEvent(
        '1',
        const PtyEvent(
          kind: 'zmodem_failed',
          sessionId: '1',
          payload: <String, Object?>{
            'source': 'zmodem',
            'transferId': '66',
            'direction': 'receive',
            'reason': 'publish_failed',
            'recoverablePartialName': '.same-name.ianvs-part',
            'stagingPreserved': true,
            'recoveryToken': '22334455667788990011aabbccddeeff',
          },
        ),
      );
      runtime.refreshSession('1');
      await tester.pump();
      await tester.pump();

      expect(
        find.textContaining(
          '.same-name.ianvs-part from Local Shell (session 1)',
        ),
        findsOneWidget,
      );
    },
  );

  desktopTestWidgets(
    'ZMODEM recovery survives session close and is consumed after Reveal',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(1200, 900);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      final fakeBindings = FakePtyBackend();
      const channel = MethodChannel('app/window_bridge');
      final bridgeCalls = <MethodCall>[];
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, (
        call,
      ) async {
        bridgeCalls.add(call);
        return call.method == 'chooseZmodemReceiveDirectory'
            ? '/chosen/downloads'
            : null;
      });
      addTearDown(
        () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          channel,
          null,
        ),
      );

      await _pumpShellScreen(tester, fakeBindings: fakeBindings);
      final container = ProviderScope.containerOf(
        tester.element(find.byType(ShellScreen)),
      );
      final runtime = container.read(terminalRuntimeControllerProvider);
      fakeBindings.zmodemRecoveryPath = '/current/downloads/.report.ianvs-part';
      fakeBindings.jsonRequests.clear();
      fakeBindings.enqueueEvent(
        '1',
        const PtyEvent(
          kind: 'zmodem_file_offer',
          sessionId: '1',
          payload: <String, Object?>{
            'source': 'zmodem',
            'transferId': '61',
            'direction': 'receive',
            'filename': 'report.bin',
            'size': 8,
            'modificationTimeSeconds': 1700000456,
          },
        ),
      );
      runtime.refreshSession('1');
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expect(
        fakeBindings.jsonRequests.lastWhere(
          (request) => request['kind'] == 'terminal.zmodem.accept_receive',
        ),
        <String, Object?>{
          'kind': 'terminal.zmodem.accept_receive',
          'transferId': '61',
          'destination': '/chosen/downloads',
        },
      );
      expect(
        find.textContaining('modified 2023-11-14 22:20:56 UTC'),
        findsOneWidget,
      );

      fakeBindings.enqueueEvent(
        '1',
        const PtyEvent(
          kind: 'zmodem_failed',
          sessionId: '1',
          payload: <String, Object?>{
            'source': 'zmodem',
            'transferId': '61',
            'direction': 'receive',
            'reason': 'publish_failed',
            'recoverablePartialName': '.report.ianvs-part',
            'stagingPreserved': true,
            'recoveryToken': '0123456789abcdef0123456789abcdef',
            'recoverablePartialPath': '/stale/downloads/.report.ianvs-part',
          },
        ),
      );
      runtime.refreshSession('1');
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      expect(runtime.isZmodemTransferActive('1'), isFalse);
      expect(
        find.textContaining('Complete file preserved as .report.ianvs-part'),
        findsOneWidget,
      );
      expect(find.textContaining('selected folder'), findsNothing);
      expect(find.textContaining('/chosen/downloads'), findsNothing);
      expect(
        find.textContaining('0123456789abcdef0123456789abcdef'),
        findsNothing,
      );
      expect(find.text('Reveal'), findsOneWidget);
      expect(
        fakeBindings.jsonRequests.where(
          (request) => request['kind'] == 'terminal.zmodem.resolve_recovery',
        ),
        isEmpty,
      );

      await tester.pump(const Duration(seconds: 5));
      expect(find.byKey(const Key('shell-zmodem-recovery')), findsOneWidget);
      expect(find.text('Reveal'), findsOneWidget);

      await container
          .read(sessionControllerProvider.notifier)
          .closeSession('1');
      await tester.pumpAndSettle();
      expect(fakeBindings.closedSessionIds, contains('1'));
      expect(find.byKey(const Key('shell-zmodem-recovery')), findsOneWidget);

      await tester.tap(find.text('Reveal'));
      await tester.pump();
      expect(
        fakeBindings.jsonRequests
            .where(
              (request) =>
                  request['kind'] == 'terminal.zmodem.resolve_recovery' ||
                  request['kind'] == 'terminal.zmodem.consume_recovery',
            )
            .toList(),
        <Map<String, Object?>>[
          <String, Object?>{
            'kind': 'terminal.zmodem.resolve_recovery',
            'recoveryToken': '0123456789abcdef0123456789abcdef',
          },
          <String, Object?>{
            'kind': 'terminal.zmodem.consume_recovery',
            'recoveryToken': '0123456789abcdef0123456789abcdef',
          },
        ],
      );
      final reveal = bridgeCalls.singleWhere(
        (call) => call.method == 'revealInFinder',
      );
      expect(reveal.arguments, <String, Object?>{
        'path': '/current/downloads/.report.ianvs-part',
      });
      expect(find.byKey(const Key('shell-zmodem-recovery')), findsNothing);
    },
  );

  desktopTestWidgets(
    'ZMODEM recovery retains transient Reveal failures and dismisses stale tokens',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(1200, 900);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      final fakeBindings = FakePtyBackend();
      const channel = MethodChannel('app/window_bridge');
      final bridgeCalls = <MethodCall>[];
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, (
        call,
      ) async {
        bridgeCalls.add(call);
        return call.method == 'chooseZmodemReceiveDirectory'
            ? '/chosen/downloads'
            : null;
      });
      addTearDown(
        () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          channel,
          null,
        ),
      );

      await _pumpShellScreen(tester, fakeBindings: fakeBindings);
      fakeBindings.zmodemRecoveryRequestFails = true;
      final container = ProviderScope.containerOf(
        tester.element(find.byType(ShellScreen)),
      );
      final runtime = container.read(terminalRuntimeControllerProvider);
      fakeBindings.jsonRequests.clear();
      fakeBindings.enqueueEvent(
        '1',
        const PtyEvent(
          kind: 'zmodem_file_offer',
          sessionId: '1',
          payload: <String, Object?>{
            'source': 'zmodem',
            'transferId': '62',
            'direction': 'receive',
            'filename': 'report.bin',
            'size': 8,
          },
        ),
      );
      runtime.refreshSession('1');
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      fakeBindings.enqueueEvent(
        '1',
        const PtyEvent(
          kind: 'zmodem_failed',
          sessionId: '1',
          payload: <String, Object?>{
            'source': 'zmodem',
            'transferId': '62',
            'direction': 'receive',
            'reason': 'publish_failed',
            'recoverablePartialName': '.report.ianvs-part',
            'stagingPreserved': true,
            'recoveryToken': 'fedcba9876543210fedcba9876543210',
          },
        ),
      );
      runtime.refreshSession('1');
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      await tester.tap(find.text('Reveal'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(
        find.text('Could not resolve the preserved ZMODEM file; try again'),
        findsOneWidget,
      );
      expect(find.byKey(const Key('shell-zmodem-recovery')), findsOneWidget);
      expect(
        find.textContaining('fedcba9876543210fedcba9876543210'),
        findsNothing,
      );
      expect(find.textContaining('/chosen/downloads'), findsNothing);
      expect(
        find.textContaining('relative/unsafe-recovery-path'),
        findsNothing,
      );
      expect(
        fakeBindings.jsonRequests
            .where(
              (request) =>
                  request['kind'] == 'terminal.zmodem.resolve_recovery' ||
                  request['kind'] == 'terminal.zmodem.consume_recovery',
            )
            .toList(),
        <Map<String, Object?>>[
          <String, Object?>{
            'kind': 'terminal.zmodem.resolve_recovery',
            'recoveryToken': 'fedcba9876543210fedcba9876543210',
          },
        ],
      );
      expect(
        bridgeCalls.where((call) => call.method == 'revealInFinder'),
        isEmpty,
      );

      fakeBindings.zmodemResponses['terminal.zmodem.dismiss_recovery'] = false;
      await tester.tap(find.byKey(const Key('shell-zmodem-recovery-dismiss')));
      await tester.pump();

      expect(find.text('Permanently discard file?'), findsOneWidget);
      expect(find.textContaining('cannot be undone'), findsOneWidget);
      expect(
        fakeBindings.jsonRequests.where(
          (request) => request['kind'] == 'terminal.zmodem.dismiss_recovery',
        ),
        isEmpty,
      );

      await tester.tap(
        find.byKey(const Key('shell-zmodem-recovery-discard-cancel')),
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('shell-zmodem-recovery')), findsOneWidget);

      await tester.tap(find.byKey(const Key('shell-zmodem-recovery-dismiss')));
      await tester.pump();
      await tester.tap(
        find.byKey(const Key('shell-zmodem-recovery-discard-confirm')),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.byKey(const Key('shell-zmodem-recovery')), findsNothing);
      expect(
        fakeBindings.jsonRequests
            .where(
              (request) =>
                  request['kind'] == 'terminal.zmodem.dismiss_recovery',
            )
            .single,
        <String, Object?>{
          'kind': 'terminal.zmodem.dismiss_recovery',
          'recoveryToken': 'fedcba9876543210fedcba9876543210',
        },
      );
    },
  );

  desktopTestWidgets(
    'ZMODEM Reveal consumes native authority safely after ShellScreen unmounts',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(1200, 900);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      final fakeBindings = FakePtyBackend();
      fakeBindings.zmodemRecoveryPath = '/chosen/.late-recovery.part';
      final shellMounted = ValueNotifier<bool>(true);
      addTearDown(shellMounted.dispose);
      const channel = MethodChannel('app/window_bridge');
      final revealCompleter = Completer<bool>();
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, (
        call,
      ) async {
        if (call.method == 'revealInFinder') {
          return revealCompleter.future;
        }
        return null;
      });
      addTearDown(
        () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          channel,
          null,
        ),
      );

      await _pumpShellScreen(
        tester,
        fakeBindings: fakeBindings,
        shellMounted: shellMounted,
      );
      final container = ProviderScope.containerOf(
        tester.element(find.byType(ShellScreen)),
      );
      final runtime = container.read(terminalRuntimeControllerProvider);
      fakeBindings.enqueueEvent(
        '1',
        const PtyEvent(
          kind: 'zmodem_detected',
          sessionId: '1',
          payload: <String, Object?>{
            'source': 'zmodem',
            'transferId': '63',
            'direction': 'receive',
          },
        ),
      );
      fakeBindings.enqueueEvent(
        '1',
        const PtyEvent(
          kind: 'zmodem_failed',
          sessionId: '1',
          payload: <String, Object?>{
            'source': 'zmodem',
            'transferId': '63',
            'direction': 'receive',
            'reason': 'publish_failed',
            'recoverablePartialName': '.late-recovery.part',
            'stagingPreserved': true,
            'recoveryToken': '00112233445566778899aabbccddeeff',
          },
        ),
      );
      runtime.refreshSession('1');
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      await tester.tap(find.text('Reveal'));
      await tester.pump();
      shellMounted.value = false;
      await tester.pump();
      expect(find.byType(ShellScreen), findsNothing);
      expect(runtime.shutdownHasStarted, isFalse);
      revealCompleter.complete(true);
      await tester.pump();
      await tester.pump();

      expect(
        fakeBindings.jsonRequests.where(
          (request) => request['kind'] == 'terminal.zmodem.consume_recovery',
        ),
        hasLength(1),
      );
      expect(tester.takeException(), isNull);
    },
  );

  desktopTestWidgets(
    'ZMODEM multi-file send keeps batch progress and clears finished names',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(1200, 900);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      final fakeBindings = FakePtyBackend();
      const channel = MethodChannel('app/window_bridge');
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        channel,
        (call) async => call.method == 'chooseZmodemSendFiles'
            ? <String>['/tmp/first.bin', '/tmp/second.bin']
            : null,
      );
      addTearDown(
        () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          channel,
          null,
        ),
      );

      await _pumpShellScreen(tester, fakeBindings: fakeBindings);
      final container = ProviderScope.containerOf(
        tester.element(find.byType(ShellScreen)),
      );
      final runtime = container.read(terminalRuntimeControllerProvider);
      fakeBindings.jsonRequests.clear();

      Future<void> deliver(String kind, Map<String, Object?> payload) async {
        fakeBindings.enqueueEvent(
          '1',
          PtyEvent(kind: kind, sessionId: '1', payload: payload),
        );
        runtime.refreshSession('1');
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));
      }

      await deliver('zmodem_detected', const <String, Object?>{
        'source': 'zmodem',
        'transferId': '55',
        'direction': 'send',
      });
      expect(
        fakeBindings.jsonRequests.lastWhere(
          (request) => request['kind'] == 'terminal.zmodem.accept_send',
        ),
        <String, Object?>{
          'kind': 'terminal.zmodem.accept_send',
          'transferId': '55',
          'files': <String>['/tmp/first.bin', '/tmp/second.bin'],
        },
      );

      await deliver('zmodem_started', const <String, Object?>{
        'source': 'zmodem',
        'transferId': '55',
        'direction': 'send',
        'fileCount': 2,
        'totalBytes': 300,
      });
      await deliver('zmodem_progress', const <String, Object?>{
        'source': 'zmodem',
        'transferId': '55',
        'direction': 'send',
        'bytesTransferred': 100,
        'totalBytes': 300,
      });
      await deliver('zmodem_file_completed', const <String, Object?>{
        'source': 'zmodem',
        'transferId': '55',
        'direction': 'send',
        'filename': 'first.bin',
        'size': 100,
        'completedFiles': 1,
      });

      var detail = tester.widget<Text>(
        find.byKey(const Key('shell-zmodem-transfer-detail')),
      );
      expect(detail.data, contains('1 / 2 files'));
      expect(detail.data, contains('100 B / 300 B'));
      expect(detail.data, isNot(contains('first.bin')));
      expect(
        tester
            .widget<LinearProgressIndicator>(
              find.byKey(const Key('shell-zmodem-transfer-progress')),
            )
            .value,
        closeTo(1 / 3, 0.001),
      );

      await deliver('zmodem_progress', const <String, Object?>{
        'source': 'zmodem',
        'transferId': '55',
        'direction': 'send',
        'bytesTransferred': 150,
        'totalBytes': 300,
      });
      await deliver('zmodem_file_skipped', const <String, Object?>{
        'source': 'zmodem',
        'transferId': '55',
        'direction': 'send',
        'filename': 'second.bin',
        'size': 200,
        'completedFiles': 1,
        'skippedFiles': 1,
      });

      detail = tester.widget<Text>(
        find.byKey(const Key('shell-zmodem-transfer-detail')),
      );
      expect(detail.data, contains('2 / 2 files'));
      expect(detail.data, contains('1 skipped'));
      expect(detail.data, contains('150 B / 300 B'));
      expect(detail.data, isNot(contains('second.bin')));
      expect(
        tester
            .widget<LinearProgressIndicator>(
              find.byKey(const Key('shell-zmodem-transfer-progress')),
            )
            .value,
        0.5,
      );
    },
  );

  desktopTestWidgets('ZMODEM picker cancel keeps a recoverable retry state', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1200, 900);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    final fakeBindings = FakePtyBackend();
    const channel = MethodChannel('app/window_bridge');
    var pickerCalls = 0;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, (
      call,
    ) async {
      if (call.method != 'chooseZmodemReceiveDirectory') {
        return null;
      }
      pickerCalls += 1;
      return pickerCalls == 1 ? null : '/retry/downloads';
    });
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        channel,
        null,
      ),
    );

    await _pumpShellScreen(tester, fakeBindings: fakeBindings);
    final container = ProviderScope.containerOf(
      tester.element(find.byType(ShellScreen)),
    );
    final runtime = container.read(terminalRuntimeControllerProvider);
    fakeBindings.jsonRequests.clear();
    fakeBindings.enqueueEvent(
      '1',
      const PtyEvent(
        kind: 'zmodem_file_offer',
        sessionId: '1',
        payload: <String, Object?>{
          'source': 'zmodem',
          'transferId': '52',
          'direction': 'receive',
          'filename': 'unknown.bin',
          'size': null,
        },
      ),
    );
    runtime.refreshSession('1');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(
      find.textContaining('Destination selection cancelled'),
      findsWidgets,
    );
    expect(
      find.byKey(const Key('shell-zmodem-transfer-retry')),
      findsOneWidget,
    );
    expect(
      fakeBindings.jsonRequests.where(
        (request) => request['kind'] != 'terminal.command_blocks',
      ),
      isEmpty,
    );

    await tester.tap(find.byKey(const Key('shell-zmodem-transfer-retry')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(pickerCalls, 2);
    expect(
      fakeBindings.jsonRequests
          .where(
            (request) => request['kind'] == 'terminal.zmodem.accept_receive',
          )
          .single,
      <String, Object?>{
        'kind': 'terminal.zmodem.accept_receive',
        'transferId': '52',
        'destination': '/retry/downloads',
      },
    );
    expect(find.byKey(const Key('shell-zmodem-transfer-retry')), findsNothing);
    expect(find.textContaining('unknown size'), findsOneWidget);
  });

  desktopTestWidgets(
    'Active ZMODEM transfer blocks pane close without losing state',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(1200, 900);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      final fakeBindings = FakePtyBackend();
      await _pumpShellScreen(tester, fakeBindings: fakeBindings);
      final container = ProviderScope.containerOf(
        tester.element(find.byType(ShellScreen)),
      );
      final runtime = container.read(terminalRuntimeControllerProvider);
      final sessions = container.read(sessionControllerProvider.notifier);
      fakeBindings.enqueueEvent(
        '1',
        const PtyEvent(
          kind: 'zmodem_started',
          sessionId: '1',
          payload: <String, Object?>{
            'source': 'zmodem',
            'transferId': '520',
            'direction': 'receive',
            'fileCount': 1,
            'totalBytes': 3,
          },
        ),
      );
      runtime.refreshSession('1');
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      expect(await sessions.closeSession('1'), isFalse);
      await tester.pump();

      expect(runtime.hasSession('1'), isTrue);
      expect(fakeBindings.closedSessionIds, isNot(contains('1')));
      expect(
        container.read(sessionControllerProvider).lastError,
        contains('Cancel the active ZMODEM transfer'),
      );
      fakeBindings.enqueueEvent(
        '1',
        const PtyEvent(
          kind: 'zmodem_cancelled',
          sessionId: '1',
          payload: <String, Object?>{
            'source': 'zmodem',
            'transferId': '520',
            'direction': 'receive',
          },
        ),
      );
      runtime.refreshSession('1');
      await tester.pump();
    },
  );

  desktopTestWidgets(
    'Native ZMODEM close busy protects an event not yet polled by Dart',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(1200, 900);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      final fakeBindings = FakePtyBackend()..failingCloseSessionIds.add('1');
      await _pumpShellScreen(tester, fakeBindings: fakeBindings);
      final container = ProviderScope.containerOf(
        tester.element(find.byType(ShellScreen)),
      );
      final runtime = container.read(terminalRuntimeControllerProvider);
      final sessions = container.read(sessionControllerProvider.notifier);
      fakeBindings.enqueueEvent(
        '1',
        const PtyEvent(
          kind: 'zmodem_detected',
          sessionId: '1',
          payload: <String, Object?>{
            'source': 'zmodem',
            'transferId': '521',
            'direction': 'send',
          },
        ),
      );

      expect(runtime.isZmodemTransferActive('1'), isFalse);
      expect(await sessions.closeSession('1'), isFalse);
      await tester.pump();

      expect(runtime.hasSession('1'), isTrue);
      expect(fakeBindings.closedSessionIds, isNot(contains('1')));
      expect(
        container.read(sessionControllerProvider).lastError,
        contains('native ZMODEM transfer'),
      );

      runtime.refreshSession('1');
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expect(runtime.activeZmodemTransferIdFor('1'), '521');
      fakeBindings.failingCloseSessionIds.remove('1');
      fakeBindings.enqueueEvent(
        '1',
        const PtyEvent(
          kind: 'zmodem_cancelled',
          sessionId: '1',
          payload: <String, Object?>{
            'source': 'zmodem',
            'transferId': '521',
            'direction': 'send',
          },
        ),
      );
      runtime.refreshSession('1');
      await tester.pump();
    },
  );

  desktopTestWidgets('ZMODEM authorization failure remains retryable', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1200, 900);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    final fakeBindings = FakePtyBackend()
      ..zmodemResponses['terminal.zmodem.accept_receive'] = false;
    const channel = MethodChannel('app/window_bridge');
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      channel,
      (call) async => call.method == 'chooseZmodemReceiveDirectory'
          ? '/chosen/downloads'
          : null,
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        channel,
        null,
      ),
    );

    await _pumpShellScreen(tester, fakeBindings: fakeBindings);
    final container = ProviderScope.containerOf(
      tester.element(find.byType(ShellScreen)),
    );
    final runtime = container.read(terminalRuntimeControllerProvider);
    fakeBindings.enqueueEvent(
      '1',
      const PtyEvent(
        kind: 'zmodem_file_offer',
        sessionId: '1',
        payload: <String, Object?>{
          'source': 'zmodem',
          'transferId': '53',
          'direction': 'receive',
          'filename': 'retry.bin',
          'size': 3,
        },
      ),
    );
    runtime.refreshSession('1');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.textContaining('Could not authorize'), findsWidgets);
    expect(
      find.byKey(const Key('shell-zmodem-transfer-retry')),
      findsOneWidget,
    );

    fakeBindings.zmodemResponses['terminal.zmodem.accept_receive'] = true;
    await tester.tap(find.byKey(const Key('shell-zmodem-transfer-retry')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(
      fakeBindings.jsonRequests
          .where(
            (request) => request['kind'] == 'terminal.zmodem.accept_receive',
          )
          .length,
      2,
    );
    expect(find.byKey(const Key('shell-zmodem-transfer-retry')), findsNothing);
  });

  desktopTestWidgets(
    'ZMODEM native start clears a lost authorization response error',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(1200, 900);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      final fakeBindings = FakePtyBackend()
        ..zmodemResponses['terminal.zmodem.accept_receive'] = false;
      const channel = MethodChannel('app/window_bridge');
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        channel,
        (call) async => call.method == 'chooseZmodemReceiveDirectory'
            ? '/chosen/downloads'
            : null,
      );
      addTearDown(
        () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          channel,
          null,
        ),
      );

      await _pumpShellScreen(tester, fakeBindings: fakeBindings);
      final container = ProviderScope.containerOf(
        tester.element(find.byType(ShellScreen)),
      );
      final runtime = container.read(terminalRuntimeControllerProvider);
      fakeBindings.enqueueEvent(
        '1',
        const PtyEvent(
          kind: 'zmodem_file_offer',
          sessionId: '1',
          payload: <String, Object?>{
            'source': 'zmodem',
            'transferId': '54',
            'direction': 'receive',
            'filename': 'accepted.bin',
            'size': 3,
          },
        ),
      );
      runtime.refreshSession('1');
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.textContaining('Could not authorize'), findsWidgets);
      expect(
        find.byKey(const Key('shell-zmodem-transfer-retry')),
        findsOneWidget,
      );

      fakeBindings.enqueueEvent(
        '1',
        const PtyEvent(
          kind: 'zmodem_started',
          sessionId: '1',
          payload: <String, Object?>{
            'source': 'zmodem',
            'transferId': '54',
            'direction': 'receive',
            'fileCount': 1,
            'totalBytes': 3,
          },
        ),
      );
      runtime.refreshSession('1');
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));

      expect(find.textContaining('Could not authorize'), findsNothing);
      expect(
        find.byKey(const Key('shell-zmodem-transfer-retry')),
        findsNothing,
      );
      expect(
        find.byKey(const Key('shell-zmodem-transfer-detail')),
        findsOneWidget,
      );

      fakeBindings.enqueueEvent(
        '1',
        const PtyEvent(
          kind: 'zmodem_file_offer',
          sessionId: '1',
          payload: <String, Object?>{
            'source': 'zmodem',
            'transferId': '54',
            'direction': 'receive',
            'filename': 'second.bin',
            'size': 4,
          },
        ),
      );
      runtime.refreshSession('1');
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expect(
        fakeBindings.jsonRequests
            .where(
              (request) => request['kind'] == 'terminal.zmodem.accept_receive',
            )
            .length,
        1,
        reason: 'native start proves the original authorization was accepted',
      );
      fakeBindings.enqueueEvent(
        '1',
        const PtyEvent(
          kind: 'zmodem_cancelled',
          sessionId: '1',
          payload: <String, Object?>{
            'source': 'zmodem',
            'transferId': '54',
            'direction': 'receive',
          },
        ),
      );
      runtime.refreshSession('1');
      await tester.pump();
    },
  );

  desktopTestWidgets(
    'ZMODEM session-switch cancel failure is visible and retryable',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(1200, 900);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      final fakeBindings = FakePtyBackend()
        ..zmodemResponses['terminal.zmodem.cancel'] = false
        ..zmodemResponses['terminal.zmodem.cancel_active'] = false;
      final notifications = <Map<String, String?>>[];
      const channel = MethodChannel('app/window_bridge');
      final picker = Completer<String?>();
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        channel,
        (call) => call.method == 'chooseZmodemReceiveDirectory'
            ? picker.future
            : Future<Object?>.value(),
      );
      addTearDown(
        () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          channel,
          null,
        ),
      );

      await _pumpShellScreen(
        tester,
        fakeBindings: fakeBindings,
        notificationSender:
            ({required title, body, identifier, expiresAfterMs}) async {
              notifications.add({
                'title': title,
                'body': body,
                'identifier': identifier,
              });
            },
      );
      final container = ProviderScope.containerOf(
        tester.element(find.byType(ShellScreen)),
      );
      final runtime = container.read(terminalRuntimeControllerProvider);
      final sessions = container.read(sessionControllerProvider.notifier);
      fakeBindings.enqueueEvent(
        '1',
        const PtyEvent(
          kind: 'zmodem_file_offer',
          sessionId: '1',
          payload: <String, Object?>{
            'source': 'zmodem',
            'transferId': '54',
            'direction': 'receive',
            'filename': 'switch.bin',
            'size': null,
          },
        ),
      );
      runtime.refreshSession('1');
      await tester.pump();

      sessions.createSession(defaultTerminalProfile());
      await tester.pump();
      picker.complete('/chosen/downloads');
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      expect(find.byKey(const Key('shell-tab-new-output-1')), findsOneWidget);
      expect(
        notifications.where(
          (notification) =>
              notification['identifier'] == 'ianvs-terminal.zmodem.1' &&
              notification['title']!.startsWith(
                'ZMODEM transfer needs attention',
              ) &&
              notification['body']!.contains('cancellation failed'),
        ),
        hasLength(1),
      );

      sessions.activateSession('1');
      await tester.pump();

      expect(find.textContaining('cancellation failed'), findsWidgets);
      expect(
        find.byKey(const Key('shell-zmodem-transfer-retry')),
        findsOneWidget,
      );
      expect(
        fakeBindings.jsonRequests
            .where((request) => request['kind'] != 'terminal.command_blocks')
            .toList()
            .reversed
            .take(2)
            .toList()
            .reversed
            .map((request) => request['kind']),
        <Object?>['terminal.zmodem.cancel', 'terminal.zmodem.cancel_active'],
      );

      fakeBindings.zmodemResponses['terminal.zmodem.cancel'] = true;
      await tester.tap(find.byKey(const Key('shell-zmodem-transfer-retry')));
      await tester.pump();
      expect(
        find.byKey(const Key('shell-zmodem-transfer-retry')),
        findsNothing,
      );
    },
  );

  desktopTestWidgets(
    'OSC 1337 download cancel and inactive pane release bytes',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(1200, 900);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      final fakeBindings = FakePtyBackend();
      const channel = MethodChannel('app/window_bridge');
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        channel,
        (call) async => null,
      );
      addTearDown(
        () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          channel,
          null,
        ),
      );

      await _pumpShellScreen(
        tester,
        fakeBindings: fakeBindings,
        desktopNotifications: true,
      );
      fakeBindings.fileDownloads[('1', 8)] = Uint8List.fromList(const <int>[1]);
      fakeBindings.enqueueEvent(
        1,
        const PtyEvent(
          kind: 'file_download',
          sessionId: '1',
          payload: <String, Object?>{
            'source': 'iterm1337',
            'transferId': '8',
            'filename': 'cancel.bin',
            'size': 1,
          },
        ),
      );
      await tester.pump(const Duration(milliseconds: 40));
      await tester.pump(const Duration(milliseconds: 300));
      await tester.tap(find.byKey(const Key('osc1337-file-download-save-8')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 20));
      await tester.pump(const Duration(milliseconds: 300));
      expect(fakeBindings.discardedFileDownloads, <(String, int)>[('1', 8)]);
      expect(find.text('Received file discarded'), findsOneWidget);

      await _tapTabContextMenuAction(tester, 'Split right');
      final container = ProviderScope.containerOf(
        tester.element(find.byType(ShellScreen)),
      );
      final splitState = container.read(sessionControllerProvider);
      final activeSessionId = splitState.activeSessionId!;
      final inactiveSessionId = splitState.tabs.single.effectivePanes
          .firstWhere((pane) => pane.sessionId != activeSessionId)
          .sessionId;
      fakeBindings.fileDownloads[(inactiveSessionId, 9)] = Uint8List.fromList(
        const <int>[2],
      );
      fakeBindings.enqueueEvent(
        inactiveSessionId,
        PtyEvent(
          kind: 'file_download',
          sessionId: inactiveSessionId,
          payload: const <String, Object?>{
            'source': 'iterm1337',
            'transferId': '9',
            'filename': 'background.bin',
            'size': 1,
          },
        ),
      );
      container
          .read(terminalRuntimeControllerProvider)
          .refreshSession(inactiveSessionId);
      await tester.pump();

      expect(find.textContaining('Received background.bin'), findsNothing);
      expect(fakeBindings.discardedFileDownloads, <(String, int)>[
        ('1', 8),
        (inactiveSessionId, 9),
      ]);
    },
  );

  desktopTestWidgets(
    'OSC 5522 prompt can remember an exact application password for the session',
    (tester) async {
      final fakeBindings = FakePtyBackend();
      var platformWrites = 0;

      await _pumpShellScreen(
        tester,
        fakeBindings: fakeBindings,
        localConfigRepository: _MemoryLocalTerminalConfigRepository(
          const LocalTerminalConfigDocument(
            clipboard: LocalTerminalClipboardConfig(
              osc52: LocalTerminalOsc52Policy.ask,
            ),
          ),
        ),
        clipboardMimeWrite: (_) async => platformWrites += 1,
      );
      final container = ProviderScope.containerOf(
        tester.element(find.byType(ShellScreen)),
      );
      final runtime = container.read(terminalRuntimeControllerProvider);
      final sessionId = container
          .read(sessionControllerProvider)
          .activeSessionId!;
      PtyEvent writeEvent(String id) => PtyEvent(
        kind: 'clipboard_mime_write',
        sessionId: sessionId,
        payload: <String, Object?>{
          'location': 'clipboard',
          'id': id,
          'password': 'shared-secret',
          'applicationName': 'Editor',
          'items': <Object?>[
            <String, Object?>{
              'mime': 'text/plain',
              'data': base64.encode(utf8.encode('hello')),
            },
          ],
        },
      );

      fakeBindings.enqueueEvent(sessionId, writeEvent('remember-first'));
      runtime.refreshSession(sessionId);
      await tester.pump(const Duration(milliseconds: 40));

      expect(find.text('Allow OSC 5522 clipboard write?'), findsOneWidget);
      expect(find.text('Application: Editor'), findsOneWidget);
      expect(find.text('Always allow'), findsOneWidget);
      expect(
        find.textContaining('future OSC 5522 clipboard reads and writes'),
        findsOneWidget,
      );
      await tester.tap(find.text('Always allow'));
      await tester.pumpAndSettle();
      expect(platformWrites, 1);

      fakeBindings.enqueueEvent(sessionId, writeEvent('remember-second'));
      runtime.refreshSession(sessionId);
      await tester.pump(const Duration(milliseconds: 40));
      await tester.pump();

      expect(find.text('Allow OSC 5522 clipboard write?'), findsNothing);
      expect(platformWrites, 2);
      expect(
        fakeBindings.writes.map(ascii.decode).join(),
        contains('type=write:status=DONE:id=remember-second'),
      );
    },
  );

  desktopTestWidgets('OSC 52 prompt identifies inactive split pane', (
    tester,
  ) async {
    final fakeBindings = FakePtyBackend();

    await _pumpShellScreen(
      tester,
      fakeBindings: fakeBindings,
      localConfigRepository: _MemoryLocalTerminalConfigRepository(
        const LocalTerminalConfigDocument(
          clipboard: LocalTerminalClipboardConfig(
            osc52: LocalTerminalOsc52Policy.ask,
          ),
        ),
      ),
      clipboardPaste: () async => 'pane preview',
    );
    await _tapTabContextMenuAction(tester, 'Split right');

    final container = ProviderScope.containerOf(
      tester.element(find.byType(ShellScreen)),
    );
    final splitState = container.read(sessionControllerProvider);
    final activeSessionId = splitState.activeSessionId!;
    final inactiveSessionId = splitState.tabs.single.effectivePanes
        .firstWhere((pane) => pane.sessionId != activeSessionId)
        .sessionId;

    fakeBindings.enqueueEvent(
      inactiveSessionId,
      PtyEvent(
        kind: 'clipboard_paste_request',
        sessionId: inactiveSessionId,
        payload: const <String, Object?>{'selection': 'c'},
      ),
    );
    container
        .read(terminalRuntimeControllerProvider)
        .refreshSession(inactiveSessionId);
    await tester.pump();

    expect(find.text('Allow OSC 52 paste read?'), findsOneWidget);
    expect(
      find.textContaining('($inactiveSessionId) · inactive pane'),
      findsOneWidget,
    );
    expect(find.text('pane preview'), findsOneWidget);
  });

  desktopTestWidgets(
    'tab badge from inactive split pane focuses originating pane',
    (tester) async {
      final fakeBindings = FakePtyBackend();

      await _pumpShellScreen(tester, fakeBindings: fakeBindings);
      await _tapTabContextMenuAction(tester, 'Split right');

      final container = ProviderScope.containerOf(
        tester.element(find.byType(ShellScreen)),
      );
      final splitState = container.read(sessionControllerProvider);
      final activeSessionId = splitState.activeSessionId!;
      final inactiveSessionId = splitState.tabs.single.effectivePanes
          .firstWhere((pane) => pane.sessionId != activeSessionId)
          .sessionId;
      final tabSessionId = splitState.tabs.single.sessionId;

      fakeBindings.enqueueEvent(
        inactiveSessionId,
        PtyEvent(
          kind: 'session_badge',
          sessionId: inactiveSessionId,
          payload: const <String, Object?>{'text': 'Deploy'},
        ),
      );
      container
          .read(terminalRuntimeControllerProvider)
          .refreshSession(inactiveSessionId);
      await tester.pump(const Duration(milliseconds: 40));

      expect(
        container.read(sessionControllerProvider).activeSessionId,
        activeSessionId,
      );
      expect(find.byKey(Key('shell-tab-badge-$tabSessionId')), findsOneWidget);
      expect(
        find.byWidgetPredicate(
          (widget) =>
              widget is Tooltip &&
              widget.message?.startsWith('OSC 1337 badge: Deploy\n') == true &&
              widget.message?.contains(
                    '($inactiveSessionId) · inactive pane',
                  ) ==
                  true &&
              widget.message?.contains('Click to focus this pane.') == true,
        ),
        findsOneWidget,
      );

      await tester.tap(find.byKey(Key('shell-tab-badge-$tabSessionId')));
      await tester.pumpAndSettle();

      expect(
        container.read(sessionControllerProvider).activeSessionId,
        inactiveSessionId,
      );
    },
  );

  desktopTestWidgets('OSC 52 paste read labels empty clipboard preview', (
    tester,
  ) async {
    final fakeBindings = FakePtyBackend();

    await _pumpShellScreen(
      tester,
      fakeBindings: fakeBindings,
      clipboardPaste: () async => '',
    );

    fakeBindings.enqueueEvent(
      1,
      const PtyEvent(
        kind: 'clipboard_paste_request',
        sessionId: '1',
        payload: <String, Object?>{'selection': 'c'},
      ),
    );
    await tester.pump(const Duration(milliseconds: 40));

    expect(find.text('Allow OSC 52 paste read?'), findsOneWidget);
    expect(find.text('Size: 0 characters / 0 bytes'), findsOneWidget);
    expect(find.text('Clipboard is empty'), findsOneWidget);
  });

  for (final action in ['New terminal in current directory', 'Split right']) {
    desktopTestWidgets(
      '$action launches at the source cwd without injecting cd',
      (tester) async {
        final fakeBindings = FakePtyBackend();
        await _pumpShellScreen(tester, fakeBindings: fakeBindings);
        fakeBindings.enqueueEvent(
          1,
          const PtyEvent(
            kind: 'shell_context',
            sessionId: '1',
            payload: <String, Object?>{
              'source': 'osc7',
              'cwd': "/tmp/项目 with spaces/'quoted'",
              'hostname': 'localhost',
            },
          ),
        );
        await tester.pump(const Duration(milliseconds: 40));
        final writesBefore = fakeBindings.writes.length;

        await _tapTabContextMenuAction(tester, action);

        expect(
          fakeBindings.lastCreatedSessionPayload!['launch'],
          containsPair('cwd', "/tmp/项目 with spaces/'quoted'"),
        );
        expect(fakeBindings.writes.skip(writesBefore), isEmpty);
        final container = ProviderScope.containerOf(
          tester.element(find.byType(ShellScreen)),
        );
        expect(container.read(sessionControllerProvider).activeSessionId, '2');
      },
    );
  }

  desktopTestWidgets(
    'split preserves the source profile instead of the default',
    (tester) async {
      final fakeBindings = FakePtyBackend();
      await _pumpShellScreen(tester, fakeBindings: fakeBindings);
      final container = ProviderScope.containerOf(
        tester.element(find.byType(ShellScreen)),
      );
      final controller = container.read(sessionControllerProvider.notifier);
      final profile = defaultTerminalProfile().copyWith(
        id: 'custom-shell',
        name: 'Custom shell',
        cwd: '/custom/start',
      );
      controller.createSession(profile);
      await tester.pumpAndSettle();
      await _tapTabContextMenuAction(tester, 'Split right', sessionId: '2');
      final pane = container
          .read(sessionControllerProvider)
          .tabs
          .last
          .effectivePanes
          .last;
      expect(pane.profileId, 'custom-shell');
      expect(
        fakeBindings.lastCreatedSessionPayload!['launch'],
        containsPair('cwd', '/custom/start'),
      );
    },
  );

  desktopTestWidgets(
    'failed same-directory launch never writes into the old session',
    (tester) async {
      final fakeBindings = FakePtyBackend();
      await _pumpShellScreen(tester, fakeBindings: fakeBindings);
      fakeBindings.enqueueEvent(
        1,
        const PtyEvent(
          kind: 'shell_context',
          sessionId: '1',
          payload: <String, Object?>{
            'source': 'osc7',
            'cwd': '/local/project',
            'hostname': 'localhost',
          },
        ),
      );
      await tester.pump(const Duration(milliseconds: 40));
      fakeBindings.failingOperations.add('createSession');
      final writesBefore = fakeBindings.writes.length;
      await _tapTabContextMenuAction(
        tester,
        'New terminal in current directory',
      );
      expect(fakeBindings.writes.skip(writesBefore), isEmpty);
      final container = ProviderScope.containerOf(
        tester.element(find.byType(ShellScreen)),
      );
      expect(container.read(sessionControllerProvider).activeSessionId, '1');
    },
  );

  desktopTestWidgets(
    'split does not inherit a remote-reported local shell cwd',
    (tester) async {
      final fakeBindings = FakePtyBackend();
      await _pumpShellScreen(tester, fakeBindings: fakeBindings);
      final initialLaunch = fakeBindings.lastCreatedSessionPayload!['launch'];
      fakeBindings.enqueueEvent(
        1,
        const PtyEvent(
          kind: 'shell_context',
          sessionId: '1',
          payload: <String, Object?>{
            'source': 'osc7',
            'cwd': '/remote/only',
            'hostname': 'remote.example',
          },
        ),
      );
      await tester.pump(const Duration(milliseconds: 40));
      await _tapTabContextMenuAction(tester, 'Split right');
      expect(
        (fakeBindings.lastCreatedSessionPayload!['launch']! as Map)['cwd'],
        (initialLaunch! as Map)['cwd'],
      );
    },
  );

  desktopTestWidgets(
    'OSC shell context remote cwd disables local duplicate affordance',
    (tester) async {
      final fakeBindings = FakePtyBackend();

      await _pumpShellScreen(tester, fakeBindings: fakeBindings);

      fakeBindings.enqueueEvent(
        1,
        const PtyEvent(
          kind: 'shell_context',
          sessionId: '1',
          payload: <String, Object?>{
            'source': 'osc7',
            'cwd': '/srv/app',
            'hostname': 'remote.example',
            'username': 'deploy',
          },
        ),
      );
      await tester.pump(const Duration(milliseconds: 40));

      await _openTabContextMenu(tester);

      expect(find.text('New terminal in current directory'), findsOneWidget);
      expect(
        find.text(
          'Unavailable: Remote-reported current directories cannot be duplicated as local sessions.',
        ),
        findsOneWidget,
      );
    },
  );

  desktopTestWidgets(
    'visible split tab badge does not mark hidden overflow tabs',
    (tester) async {
      final fakeBindings = FakePtyBackend();

      await _pumpShellScreen(tester, fakeBindings: fakeBindings);

      final container = ProviderScope.containerOf(
        tester.element(find.byType(ShellScreen)),
      );
      final controller = container.read(sessionControllerProvider.notifier);
      final profile = defaultTerminalProfile();
      controller.splitActiveSession(profile, TerminalSplitAxis.horizontal);
      await tester.pumpAndSettle();

      final visibleSplitTab = container
          .read(sessionControllerProvider)
          .tabs
          .firstWhere((tab) => tab.effectivePanes.length > 1);
      final inactiveSplitSessionId = visibleSplitTab.effectivePanes
          .firstWhere(
            (pane) => pane.sessionId != visibleSplitTab.activeSessionId,
          )
          .sessionId;

      fakeBindings.enqueueEvent(
        inactiveSplitSessionId,
        PtyEvent(
          kind: 'session_badge',
          sessionId: inactiveSplitSessionId,
          payload: const <String, Object?>{'text': 'Deploy'},
        ),
      );
      container
          .read(terminalRuntimeControllerProvider)
          .refreshSession(inactiveSplitSessionId);

      for (var index = 0; index < 11; index += 1) {
        controller.createSession(profile);
      }
      await tester.pumpAndSettle();

      expect(
        find.byKey(const Key('shell-tab-overflow-button')),
        findsOneWidget,
      );
      expect(
        find.byKey(Key('shell-tab-badge-${visibleSplitTab.sessionId}')),
        findsOneWidget,
      );
      expect(find.byKey(const Key('shell-tab-overflow-badge')), findsNothing);
    },
  );

  desktopTestWidgets(
    'overflow tab new output dot can focus an inactive pane inside a hidden split tab',
    (tester) async {
      final fakeBindings = FakePtyBackend();

      await _pumpShellScreen(tester, fakeBindings: fakeBindings);

      final container = ProviderScope.containerOf(
        tester.element(find.byType(ShellScreen)),
      );
      final controller = container.read(sessionControllerProvider.notifier);
      final profile = defaultTerminalProfile();
      for (var index = 0; index < 11; index += 1) {
        controller.createSession(profile);
      }
      controller.splitActiveSession(profile, TerminalSplitAxis.horizontal);
      controller.activateSession('1');
      await tester.pumpAndSettle();

      final splitTab = container
          .read(sessionControllerProvider)
          .tabs
          .firstWhere((tab) => tab.sessionId == '12');
      final inactiveSplitSessionId = splitTab.effectivePanes
          .firstWhere((pane) => pane.sessionId != splitTab.activeSessionId)
          .sessionId;

      fakeBindings.setFrame(inactiveSplitSessionId, <String, Object?>{
        'rows': <Object?>[
          <String, Object?>{
            'index': 0,
            'text': 'hidden pane output',
            'style_runs': <Object?>[],
          },
        ],
        'cursor': <String, Object?>{'row': 0, 'col': 18, 'visible': true},
        'selection': null,
        'viewport_rows': 24,
        'viewport_cols': 80,
        'dirty_ranges': <Object?>[
          <String, Object?>{'start': 0, 'end': 1},
        ],
        'scrollback_offset': 0,
        'scrollback_max_offset': 0,
      });
      container
          .read(terminalRuntimeControllerProvider)
          .refreshSession(inactiveSplitSessionId);
      await tester.pump(const Duration(milliseconds: 40));

      expect(
        find.byKey(const Key('shell-tab-overflow-button')),
        findsOneWidget,
      );
      expect(find.byKey(const Key('shell-tab-new-output-12')), findsNothing);
      expect(
        find.descendant(
          of: find.byKey(const Key('shell-tab-overflow-new-output')),
          matching: find.byWidgetPredicate(
            (widget) =>
                widget is Tooltip &&
                widget.message?.contains('New output in a hidden tab.') ==
                    true &&
                widget.message?.contains('Pane:') == true &&
                widget.message?.contains('inactive pane') == true &&
                widget.message?.contains('Click to focus this pane.') == true,
          ),
        ),
        findsOneWidget,
      );

      await tester.tap(find.byKey(const Key('shell-tab-overflow-button')));
      await tester.pumpAndSettle();

      final overflowDot = find.byKey(const Key('shell-tab-new-output-12'));
      expect(overflowDot, findsOneWidget);
      expect(
        find.descendant(
          of: overflowDot,
          matching: find.byWidgetPredicate(
            (widget) =>
                widget is Tooltip &&
                widget.message?.contains('New output in a split pane.') ==
                    true &&
                widget.message?.contains('Pane:') == true &&
                widget.message?.contains('inactive pane') == true &&
                widget.message?.contains('Click to focus this pane.') == true,
          ),
        ),
        findsOneWidget,
      );

      await tester.tap(overflowDot);
      await tester.pumpAndSettle();

      expect(
        container.read(sessionControllerProvider).activeSessionId,
        inactiveSplitSessionId,
      );
      expect(find.byKey(const Key('shell-tab-overflow-panel')), findsNothing);
      expect(find.byKey(const Key('shell-tab-new-output-12')), findsNothing);
    },
  );

  desktopTestWidgets(
    'overflow new output marker can focus a hidden split pane',
    (tester) async {
      final fakeBindings = FakePtyBackend();

      await _pumpShellScreen(tester, fakeBindings: fakeBindings);

      final container = ProviderScope.containerOf(
        tester.element(find.byType(ShellScreen)),
      );
      final controller = container.read(sessionControllerProvider.notifier);
      final profile = defaultTerminalProfile();
      for (var index = 0; index < 11; index += 1) {
        controller.createSession(profile);
      }
      controller.splitActiveSession(profile, TerminalSplitAxis.horizontal);
      controller.activateSession('1');
      await tester.pumpAndSettle();

      final splitTab = container
          .read(sessionControllerProvider)
          .tabs
          .firstWhere((tab) => tab.sessionId == '12');
      final inactiveSplitSessionId = splitTab.effectivePanes
          .firstWhere((pane) => pane.sessionId != splitTab.activeSessionId)
          .sessionId;

      fakeBindings.setFrame(inactiveSplitSessionId, <String, Object?>{
        'rows': <Object?>[
          <String, Object?>{
            'index': 0,
            'text': 'hidden pane output',
            'style_runs': <Object?>[],
          },
        ],
        'cursor': <String, Object?>{'row': 0, 'col': 18, 'visible': true},
        'selection': null,
        'viewport_rows': 24,
        'viewport_cols': 80,
        'dirty_ranges': <Object?>[
          <String, Object?>{'start': 0, 'end': 1},
        ],
        'scrollback_offset': 0,
        'scrollback_max_offset': 0,
      });
      container
          .read(terminalRuntimeControllerProvider)
          .refreshSession(inactiveSplitSessionId);
      await tester.pump(const Duration(milliseconds: 40));

      expect(
        find.byKey(const Key('shell-tab-overflow-new-output')),
        findsOneWidget,
      );
      expect(
        container.read(sessionControllerProvider).activeSessionId,
        isNot(inactiveSplitSessionId),
      );

      await tester.tap(find.byKey(const Key('shell-tab-overflow-button')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('shell-tab-overflow-panel')), findsOneWidget);
      expect(
        find.byKey(const Key('shell-tab-overflow-new-output')),
        findsNothing,
      );

      await tester.tap(find.byKey(const Key('shell-tab-overflow-button')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('shell-tab-overflow-panel')), findsNothing);
      expect(
        find.byKey(const Key('shell-tab-overflow-new-output')),
        findsOneWidget,
      );

      await tester.tap(find.byKey(const Key('shell-tab-overflow-new-output')));
      await tester.pumpAndSettle();

      expect(
        container.read(sessionControllerProvider).activeSessionId,
        inactiveSplitSessionId,
      );
      expect(find.byKey(const Key('shell-tab-overflow-panel')), findsNothing);
      expect(
        find.byKey(const Key('shell-tab-overflow-new-output')),
        findsNothing,
      );
    },
  );

  desktopTestWidgets(
    'hidden overflow new output marker prioritizes inactive pane in active hidden split tab',
    (tester) async {
      final fakeBindings = FakePtyBackend();

      await _pumpShellScreen(tester, fakeBindings: fakeBindings);

      final container = ProviderScope.containerOf(
        tester.element(find.byType(ShellScreen)),
      );
      final controller = container.read(sessionControllerProvider.notifier);
      final profile = defaultTerminalProfile();
      for (var index = 0; index < 11; index += 1) {
        controller.createSession(profile);
      }
      controller.splitActiveSession(profile, TerminalSplitAxis.horizontal);
      controller.activateSession('1');
      await tester.pumpAndSettle();

      final splitTab = container
          .read(sessionControllerProvider)
          .tabs
          .firstWhere((tab) => tab.sessionId == '12');
      final activeHiddenSessionId = splitTab.effectivePanes.first.sessionId;
      final inactiveHiddenSessionId = splitTab.effectivePanes
          .firstWhere((pane) => pane.sessionId != activeHiddenSessionId)
          .sessionId;

      for (final entry in <String, String>{
        activeHiddenSessionId: 'active hidden output',
        inactiveHiddenSessionId: 'inactive hidden output',
      }.entries) {
        fakeBindings.setFrame(entry.key, <String, Object?>{
          'rows': <Object?>[
            <String, Object?>{
              'index': 0,
              'text': entry.value,
              'style_runs': <Object?>[],
            },
          ],
          'cursor': <String, Object?>{
            'row': 0,
            'col': entry.value.length,
            'visible': true,
          },
          'selection': null,
          'viewport_rows': 24,
          'viewport_cols': 80,
          'dirty_ranges': <Object?>[
            <String, Object?>{'start': 0, 'end': 1},
          ],
          'scrollback_offset': 0,
          'scrollback_max_offset': 0,
        });
        container
            .read(terminalRuntimeControllerProvider)
            .refreshSession(entry.key);
        await tester.pump(const Duration(milliseconds: 40));
      }

      controller.activateSession(activeHiddenSessionId);
      await tester.pumpAndSettle();
      expect(
        container.read(sessionControllerProvider).activeSessionId,
        activeHiddenSessionId,
      );
      expect(
        find.byKey(const Key('shell-tab-overflow-new-output')),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byKey(const Key('shell-tab-overflow-new-output')),
          matching: find.byWidgetPredicate((widget) {
            if (widget is! Tooltip || widget.message == null) {
              return false;
            }
            final message = widget.message!;
            final inactiveIndex = message.indexOf(
              '($inactiveHiddenSessionId) · inactive pane',
            );
            final activeIndex = message.indexOf(
              '($activeHiddenSessionId) · active pane',
            );
            return message.contains('New output in 2 hidden panes.') &&
                message.contains(
                  'Click to focus the first pane with new output.',
                ) &&
                inactiveIndex >= 0 &&
                activeIndex >= 0 &&
                inactiveIndex < activeIndex;
          }),
        ),
        findsOneWidget,
      );

      await tester.tap(find.byKey(const Key('shell-tab-overflow-new-output')));
      await tester.pumpAndSettle();

      expect(
        container.read(sessionControllerProvider).activeSessionId,
        inactiveHiddenSessionId,
      );
    },
  );

  desktopTestWidgets(
    'OSC notification stays in the tab instead of a snackbar',
    (tester) async {
      final fakeBindings = FakePtyBackend();

      await _pumpShellScreen(tester, fakeBindings: fakeBindings);
      await _tapTabContextMenuAction(tester, 'Split right');

      final container = ProviderScope.containerOf(
        tester.element(find.byType(ShellScreen)),
      );
      final splitState = container.read(sessionControllerProvider);
      final activeSessionId = splitState.activeSessionId!;
      final inactiveSessionId = splitState.tabs.single.effectivePanes
          .firstWhere((pane) => pane.sessionId != activeSessionId)
          .sessionId;

      fakeBindings.enqueueEvent(
        inactiveSessionId,
        PtyEvent(
          kind: 'session_notification',
          sessionId: inactiveSessionId,
          payload: const <String, Object?>{
            'source': 'osc777',
            'title': 'Build',
            'message': 'Inactive pane done',
          },
        ),
      );
      container
          .read(terminalRuntimeControllerProvider)
          .refreshSession(inactiveSessionId);
      await tester.pump(const Duration(milliseconds: 40));

      expect(find.byType(SnackBar), findsNothing);

      final notificationSignal = find.byKey(
        Key('shell-tab-pane-signal-${splitState.tabs.single.sessionId}'),
      );
      expect(notificationSignal, findsOneWidget);

      await tester.tap(notificationSignal);
      await tester.pumpAndSettle();

      expect(find.text('Build'), findsOneWidget);
      expect(find.textContaining('Inactive pane done'), findsOneWidget);

      await tester.tap(
        find.byKey(const Key('shell-tab-notification-0-dismiss')),
      );
      await tester.pumpAndSettle();

      expect(notificationSignal, findsNothing);
      expect(
        container.read(sessionControllerProvider).activeSessionId,
        activeSessionId,
      );
    },
  );

  for (final scenario in [
    (source: 'osc9', theme: ThemeMode.light, textScale: 1.0),
    (source: 'osc777', theme: ThemeMode.dark, textScale: 1.0),
    (source: 'osc99', theme: ThemeMode.dark, textScale: 2.0),
  ]) {
    desktopTestWidgets(
      'manual notification removal supports ${scenario.source} without an ID',
      (tester) async {
        tester.platformDispatcher.textScaleFactorTestValue = scenario.textScale;
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        final backend = FakePtyBackend();
        await _pumpShellScreen(
          tester,
          fakeBindings: backend,
          themeMode: scenario.theme,
        );
        final container = ProviderScope.containerOf(
          tester.element(find.byType(ShellScreen)),
        );
        final sessionId = container
            .read(sessionControllerProvider)
            .activeSessionId!;

        for (final message in ['First', 'Second', 'Second']) {
          backend.enqueueEvent(
            sessionId,
            PtyEvent(
              kind: 'session_notification',
              sessionId: sessionId,
              payload: <String, Object?>{
                'source': scenario.source,
                'title': 'Build',
                'message': message,
              },
            ),
          );
        }
        container
            .read(terminalRuntimeControllerProvider)
            .refreshSession(sessionId);
        await tester.pump();
        backend.writes.clear();
        backend.jsonRequests.clear();

        final signal = find.byKey(Key('shell-tab-pane-signal-$sessionId'));
        await tester.tap(signal);
        await tester.pumpAndSettle();
        final remove = find.byKey(
          const Key('shell-tab-notification-0-dismiss'),
        );
        await tester.ensureVisible(remove);
        await tester.tap(remove);
        await tester.pumpAndSettle();

        final retained = container
            .read(sessionControllerProvider)
            .tabs
            .single
            .activePane
            .recentNotifications;
        // OSC 9/777 collapse duplicate bursts into a single removable row.
        expect(retained, hasLength(scenario.source == 'osc99' ? 2 : 1));
        expect(retained.last.message, 'First');
        expect(signal, findsOneWidget);
        expect(backend.writes, isEmpty);
        expect(
          backend.jsonRequests.where(
            (request) =>
                request['kind'] == 'terminal.dismiss_osc99_notification',
          ),
          isEmpty,
        );
        expect(tester.takeException(), isNull);

        await tester.tap(signal);
        await tester.pumpAndSettle();
        await tester.tap(
          find.byKey(const Key('shell-tab-notification-clear-all')),
        );
        await tester.pumpAndSettle();
        expect(signal, findsNothing);
      },
    );
  }

  desktopTestWidgets(
    'manual notification clear all covers every tab pane and hidden history',
    (tester) async {
      final backend = FakePtyBackend();
      await _pumpShellScreen(tester, fakeBindings: backend);
      await _tapTabContextMenuAction(tester, 'Split right');
      final container = ProviderScope.containerOf(
        tester.element(find.byType(ShellScreen)),
      );
      final splitTab = container.read(sessionControllerProvider).tabs.single;
      final rootId = splitTab.sessionId;
      final splitId = splitTab.activePane.sessionId;
      container
          .read(sessionControllerProvider.notifier)
          .createSession(defaultTerminalProfile());
      await tester.pumpAndSettle();
      final otherId = container
          .read(sessionControllerProvider)
          .activeSessionId!;

      void enqueue(String sessionId, Map<String, Object?> payload) {
        backend.enqueueEvent(
          sessionId,
          PtyEvent(
            kind: 'session_notification',
            sessionId: sessionId,
            payload: payload,
          ),
        );
      }

      for (var index = 0; index < 8; index += 1) {
        enqueue(rootId, {
          'source': 'osc777',
          'title': 'History $index',
          'message': 'Earlier notification',
        });
      }
      enqueue(splitId, {
        'source': 'osc99',
        'id': 'deploy',
        'title': 'Deploy',
        'message': 'Done',
        'reportClose': true,
        'expiresAfterMs': 10000,
      });
      enqueue(splitId, {
        'source': 'osc99',
        'id': 'persistent',
        'title': 'Persistent',
        'message': 'No close report requested',
      });
      enqueue(otherId, {
        'source': 'osc9',
        'title': 'Other tab',
        'message': 'Keep this notification',
      });
      for (final id in [rootId, splitId, otherId]) {
        container.read(terminalRuntimeControllerProvider).refreshSession(id);
      }
      await tester.pump();
      backend.writes.clear();
      backend.jsonRequests.clear();

      final signal = find.byKey(Key('shell-tab-pane-signal-$rootId'));
      await tester.tap(signal);
      await tester.pumpAndSettle();
      expect(
        find.byKey(const Key('shell-tab-notification-5-dismiss')),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('shell-tab-notification-6-dismiss')),
        findsNothing,
      );

      enqueue(rootId, {
        'source': 'osc9',
        'title': 'New arrival',
        'message': 'Arrived while the menu was open',
      });
      container.read(terminalRuntimeControllerProvider).refreshSession(rootId);
      await tester.pump();
      await tester.tap(
        find.byKey(const Key('shell-tab-notification-clear-all')),
      );
      await tester.pumpAndSettle();

      final state = container.read(sessionControllerProvider);
      final clearedTab = state.tabs.firstWhere(
        (tab) => tab.sessionId == rootId,
      );
      expect(
        clearedTab.paneFor(rootId)!.recentNotifications.single.title,
        'New arrival',
      );
      expect(clearedTab.paneFor(splitId)!.recentNotifications, isEmpty);
      expect(
        state.tabs.last.activePane.recentNotifications.single.title,
        'Other tab',
      );
      expect(state.activeSessionId, otherId);
      expect(backend.writes.map(utf8.decode), [
        '\x1b]99;i=deploy:p=close;\x1b\\',
      ]);
      expect(
        backend.jsonRequests
            .where(
              (request) =>
                  request['kind'] == 'terminal.dismiss_osc99_notification',
            )
            .map((request) => request['id']),
        unorderedEquals(['deploy', 'persistent']),
      );

      await tester.pump(const Duration(seconds: 11));
      expect(backend.writes, hasLength(1));
      await tester.tap(signal);
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(const Key('shell-tab-notification-clear-all')),
      );
      await tester.pumpAndSettle();
      expect(signal, findsNothing);
      expect(find.byKey(Key('shell-tab-pane-signal-$otherId')), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  desktopTestWidgets(
    'OSC 99 system notification keeps stable ID, expiry and close',
    (tester) async {
      final fakeBindings = FakePtyBackend();
      final delivered = <Map<String, Object?>>[];
      final closed = <String>[];

      await _pumpShellScreen(
        tester,
        fakeBindings: fakeBindings,
        notificationSender:
            ({required title, body, identifier, expiresAfterMs}) async {
              delivered.add({
                'title': title,
                'body': body,
                'identifier': identifier,
                'expiresAfterMs': expiresAfterMs,
              });
            },
        notificationCloser: (identifier) async {
          closed.add(identifier);
        },
      );
      final container = ProviderScope.containerOf(
        tester.element(find.byType(ShellScreen)),
      );
      final tabCountBefore = container
          .read(sessionControllerProvider)
          .tabs
          .length;
      await _tapCommandMenuAction(tester, const Key('shell-top-new-tab'));
      await _chooseDefaultLocalSession(tester);
      expect(
        container.read(sessionControllerProvider).tabs,
        hasLength(tabCountBefore + 1),
      );

      for (final event in <PtyEvent>[
        const PtyEvent(
          kind: 'session_notification',
          sessionId: '1',
          payload: <String, Object?>{
            'source': 'osc99',
            'action': 'show',
            'id': 'build',
            'title': 'Build',
            'message': 'Started',
            'expiresAfterMs': 250,
          },
        ),
        const PtyEvent(
          kind: 'session_notification',
          sessionId: '1',
          payload: <String, Object?>{
            'source': 'osc99',
            'action': 'update',
            'id': 'build',
            'title': 'Build',
            'message': 'Complete',
            'expiresAfterMs': 500,
          },
        ),
      ]) {
        fakeBindings.enqueueEvent('1', event);
        container.read(terminalRuntimeControllerProvider).refreshSession('1');
        await tester.pump();
      }

      expect(delivered, hasLength(2));
      expect(
        delivered.map((notification) => notification['identifier']).toSet(),
        <Object?>{'ianvs-terminal.osc.1.build'},
      );
      expect(delivered.first['expiresAfterMs'], 250);
      expect(delivered.last['expiresAfterMs'], 500);
      expect(delivered.last['body'], 'Complete');

      fakeBindings.enqueueEvent(
        '1',
        const PtyEvent(
          kind: 'session_notification',
          sessionId: '1',
          payload: <String, Object?>{
            'source': 'osc99',
            'action': 'close',
            'id': 'build',
            'title': '',
            'message': '',
          },
        ),
      );
      container.read(terminalRuntimeControllerProvider).refreshSession('1');
      await tester.pump();

      expect(closed, <String>['ianvs-terminal.osc.1.build']);
      expect(
        container
            .read(sessionControllerProvider)
            .tabs
            .first
            .paneFor('1')!
            .recentNotifications,
        isEmpty,
      );
    },
  );

  desktopTestWidgets(
    'command finished notification identifies inactive split pane',
    (tester) async {
      final fakeBindings = FakePtyBackend();
      final notifications = <Map<String, String?>>[];

      await _pumpShellScreen(
        tester,
        fakeBindings: fakeBindings,
        notificationSender:
            ({required title, body, identifier, expiresAfterMs}) async {
              notifications.add({
                'title': title,
                'body': body,
                'identifier': identifier,
              });
            },
      );

      await _tapTabContextMenuAction(tester, 'Split right');
      final container = ProviderScope.containerOf(
        tester.element(find.byType(ShellScreen)),
      );
      final paneOneTitle = container
          .read(sessionControllerProvider)
          .tabs
          .single
          .paneFor('1')!
          .title;

      fakeBindings.enqueueEvent(
        1,
        const PtyEvent(
          kind: 'shell_context',
          sessionId: '1',
          payload: <String, Object?>{
            'source': 'osc7',
            'cwd': '/srv/app',
            'hostname': 'remote.example',
            'username': 'deploy',
          },
        ),
      );
      container.read(terminalRuntimeControllerProvider).refreshSession('1');
      await tester.pump();

      fakeBindings.enqueueEvent(
        1,
        const PtyEvent(
          kind: 'shell_hook',
          sessionId: '1',
          payload: <String, Object?>{
            'hook': 'command_finished',
            'command': 'deploy staging --token super-secret',
            'exit_code': 0,
          },
        ),
      );
      container.read(terminalRuntimeControllerProvider).refreshSession('1');
      await tester.pump(const Duration(milliseconds: 40));

      expect(notifications, hasLength(1));
      expect(
        notifications.single['title'],
        'Command finished on deploy@remote.example in $paneOneTitle · pane 1',
      );
      expect(notifications.single['body'], 'Exit code 0');
      expect(
        notifications.single['identifier'],
        startsWith('ianvs-terminal.command.1.'),
      );
      for (final field in const <String>['title', 'body', 'identifier']) {
        final value = notifications.single[field] ?? '';
        expect(value, isNot(contains('deploy staging --token super-secret')));
        expect(value, isNot(contains('--token')));
        expect(value, isNot(contains('super-secret')));
      }
    },
  );

  desktopTestWidgets(
    'activity bell and exit notifications identify inactive split pane',
    (tester) async {
      final fakeBindings = FakePtyBackend();
      final notifications = <Map<String, String?>>[];

      Map<String, Object?> frameWithText(String text) {
        return <String, Object?>{
          'rows': <Object?>[
            <String, Object?>{
              'index': 0,
              'text': text,
              'style_runs': <Object?>[],
            },
          ],
          'cursor': <String, Object?>{'row': 0, 'col': text.length},
          'selection': null,
          'viewport_rows': 24,
          'viewport_cols': 80,
          'dirty_ranges': <Object?>[
            <String, Object?>{'start': 0, 'end': 1},
          ],
          'scrollback_offset': 0,
          'scrollback_max_offset': 0,
        };
      }

      await _pumpShellScreen(
        tester,
        fakeBindings: fakeBindings,
        notificationSender:
            ({required title, body, identifier, expiresAfterMs}) async {
              notifications.add({
                'title': title,
                'body': body,
                'identifier': identifier,
              });
            },
      );

      await _tapTabContextMenuAction(tester, 'Split right');
      final container = ProviderScope.containerOf(
        tester.element(find.byType(ShellScreen)),
      );
      final splitState = container.read(sessionControllerProvider);
      final activeSessionId = splitState.activeSessionId!;
      final tab = splitState.tabs.single;
      final inactivePane = tab.effectivePanes.firstWhere(
        (pane) => pane.sessionId != activeSessionId,
      );
      final inactiveSessionId = inactivePane.sessionId;
      final inactivePaneIndex = tab.effectivePanes.indexWhere(
        (pane) => pane.sessionId == inactiveSessionId,
      );
      final inactivePaneLabel =
          '${inactivePane.title} · pane ${inactivePaneIndex + 1}';

      fakeBindings.setFrame(
        inactiveSessionId,
        frameWithText('TOKEN=super-secret-output one'),
      );
      container
          .read(terminalRuntimeControllerProvider)
          .refreshSession(inactiveSessionId);
      await tester.pump(const Duration(milliseconds: 40));
      fakeBindings.setFrame(
        inactiveSessionId,
        frameWithText('TOKEN=super-secret-output two'),
      );
      container
          .read(terminalRuntimeControllerProvider)
          .refreshSession(inactiveSessionId);
      await tester.pump(const Duration(milliseconds: 40));

      await tester.pump(const Duration(milliseconds: 250));
      fakeBindings.enqueueEvent(
        inactiveSessionId,
        PtyEvent(kind: 'bell', sessionId: inactiveSessionId),
      );
      container
          .read(terminalRuntimeControllerProvider)
          .refreshSession(inactiveSessionId);
      await tester.pump(const Duration(milliseconds: 40));

      fakeBindings.enqueueEvent(
        inactiveSessionId,
        PtyEvent(
          kind: 'exit',
          sessionId: inactiveSessionId,
          payload: const <String, Object?>{'code': 7},
        ),
      );
      container
          .read(terminalRuntimeControllerProvider)
          .refreshSession(inactiveSessionId);
      await tester.pump(const Duration(milliseconds: 40));

      final activityNotifications = notifications
          .where(
            (notification) =>
                notification['title'] == 'Activity in ${tab.title}' &&
                notification['identifier'] ==
                    'ianvs-terminal.activity.${tab.sessionId}',
          )
          .toList(growable: false);
      expect(activityNotifications, hasLength(1));
      expect(
        activityNotifications.single['body'],
        'New terminal output is available.',
      );
      for (final field in const <String>['title', 'body', 'identifier']) {
        final value = activityNotifications.single[field] ?? '';
        expect(value, isNot(contains('TOKEN=super-secret-output')));
        expect(value, isNot(contains('TOKEN')));
        expect(value, isNot(contains('secret')));
      }
      expect(
        notifications.where(
          (notification) =>
              notification['title'] == 'Bell in $inactivePaneLabel' &&
              notification['body'] == 'The terminal requested attention.' &&
              notification['identifier'] ==
                  'ianvs-terminal.bell.$inactiveSessionId',
        ),
        hasLength(1),
      );
      expect(
        notifications.where(
          (notification) =>
              notification['title'] == 'Session ended' &&
              notification['body'] ==
                  '$inactivePaneLabel exited with code 7.' &&
              notification['identifier']?.startsWith(
                    'ianvs-terminal.exit.$inactiveSessionId.',
                  ) ==
                  true,
        ),
        hasLength(1),
      );
    },
  );

  desktopTestWidgets(
    'shell shortcuts honor local config keybinding overrides',
    (tester) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.macOS;
      addTearDown(() => debugDefaultTargetPlatformOverride = null);

      final fakeBindings = FakePtyBackend();
      final localConfigRepository = _MemoryLocalTerminalConfigRepository(
        const LocalTerminalConfigDocument(
          keybindings: LocalTerminalKeybindingsConfig(
            overrides: {
              TerminalActionId.openDefaults: LocalTerminalKeyBindingOverride(
                binding: LocalTerminalKeyBinding(
                  scope: TerminalKeyBindingScope.focusedApp,
                  key: 'Key N',
                  meta: true,
                ),
              ),
            },
          ),
        ),
      );

      await _pumpShellScreen(
        tester,
        fakeBindings: fakeBindings,
        localConfigRepository: localConfigRepository,
      );
      await tester.tap(find.byType(TerminalViewport));
      await tester.pump();

      await tester.sendKeyDownEvent(
        LogicalKeyboardKey.metaLeft,
        platform: 'macos',
      );
      await tester.sendKeyDownEvent(LogicalKeyboardKey.keyN, platform: 'macos');
      await tester.sendKeyUpEvent(LogicalKeyboardKey.keyN, platform: 'macos');
      await tester.sendKeyUpEvent(
        LogicalKeyboardKey.metaLeft,
        platform: 'macos',
      );
      await tester.pumpAndSettle();

      debugDefaultTargetPlatformOverride = null;

      expect(find.byTooltip('Close defaults'), findsOneWidget);
    },
  );

  desktopTestWidgets('shortcut editor saves and hot-reloads an override', (
    tester,
  ) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.macOS;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);

    final localConfigRepository = _MemoryLocalTerminalConfigRepository(
      const LocalTerminalConfigDocument(),
    );
    await _pumpShellScreen(
      tester,
      fakeBindings: FakePtyBackend(),
      localConfigRepository: localConfigRepository,
    );

    await _openCommandMenu(tester);
    await tester.ensureVisible(find.text('Defaults & appearance'));
    await tester.tap(find.text('Defaults & appearance'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('defaults-section-shortcuts')));
    await tester.pumpAndSettle();
    final filter = find.byKey(const Key('shortcut-editor-filter'));
    await tester.enterText(filter, 'new tab');
    await tester.pump();
    final editNewTab = find.byKey(const Key('shortcut-edit-newTab'));
    await tester.ensureVisible(editNewTab);
    await tester.pumpAndSettle();
    await tester.tap(editNewTab);
    await tester.pumpAndSettle();

    await tester.sendKeyDownEvent(
      LogicalKeyboardKey.metaLeft,
      platform: 'macos',
    );
    await tester.sendKeyDownEvent(LogicalKeyboardKey.keyN, platform: 'macos');
    await tester.sendKeyUpEvent(LogicalKeyboardKey.keyN, platform: 'macos');
    await tester.sendKeyUpEvent(LogicalKeyboardKey.metaLeft, platform: 'macos');
    await tester.pump();
    await tester.tap(find.byKey(const Key('shortcut-capture-apply')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('defaults-save')));
    await tester.pumpAndSettle();

    final savedBinding = localConfigRepository
        .savedDocuments
        .last
        .keybindings
        .overrides[TerminalActionId.newTab]
        ?.binding;
    expect(savedBinding?.key, 'Key N');
    expect(savedBinding?.meta, isTrue);

    final container = ProviderScope.containerOf(
      tester.element(find.byType(ShellScreen)),
    );
    expect(container.read(sessionControllerProvider).tabs, hasLength(1));
    await tester.tap(find.byType(TerminalViewport));
    await tester.pump();
    await _sendMetaShortcut(tester, LogicalKeyboardKey.keyN);
    if (find.byKey(const Key('new-session-launcher')).evaluate().isNotEmpty) {
      await _chooseDefaultLocalSession(tester);
    }
    expect(container.read(sessionControllerProvider).tabs, hasLength(2));
    debugDefaultTargetPlatformOverride = null;
  });

  desktopTestWidgets('shortcut editor restores defaults and hot-reloads them', (
    tester,
  ) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.macOS;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);

    final localConfigRepository = _MemoryLocalTerminalConfigRepository(
      const LocalTerminalConfigDocument(
        keybindings: LocalTerminalKeybindingsConfig(
          overrides: {
            TerminalActionId.newTab: LocalTerminalKeyBindingOverride(
              binding: LocalTerminalKeyBinding(
                scope: TerminalKeyBindingScope.focusedApp,
                key: 'Key N',
                meta: true,
              ),
            ),
          },
        ),
      ),
    );
    await _pumpShellScreen(
      tester,
      fakeBindings: FakePtyBackend(),
      localConfigRepository: localConfigRepository,
    );

    await _openCommandMenu(tester);
    await tester.ensureVisible(find.text('Defaults & appearance'));
    await tester.tap(find.text('Defaults & appearance'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('defaults-section-shortcuts')));
    await tester.pumpAndSettle();
    final restoreAll = find.byKey(const Key('shortcut-editor-restore-all'));
    await tester.tap(restoreAll);
    await tester.pump();
    await tester.tap(find.byKey(const Key('defaults-save')));
    await tester.pumpAndSettle();

    expect(
      localConfigRepository.savedDocuments.last.keybindings,
      const LocalTerminalKeybindingsConfig(),
    );
    final container = ProviderScope.containerOf(
      tester.element(find.byType(ShellScreen)),
    );
    expect(container.read(sessionControllerProvider).tabs, hasLength(1));
    await tester.tap(find.byType(TerminalViewport));
    await tester.pump();
    await _sendMetaShortcut(tester, LogicalKeyboardKey.keyN);
    expect(container.read(sessionControllerProvider).tabs, hasLength(1));
    await _sendMetaShortcut(tester, LogicalKeyboardKey.keyT);
    expect(container.read(sessionControllerProvider).tabs, hasLength(2));
    debugDefaultTargetPlatformOverride = null;
  });

  for (final scenario in [
    (hook: 'preexec', bracketed: true, confirm: false, large: false),
    (hook: 'precmd', bracketed: true, confirm: true, large: false),
    (hook: 'command_finished', bracketed: true, confirm: true, large: false),
    (hook: 'preexec', bracketed: false, confirm: true, large: false),
    (hook: 'unknown', bracketed: true, confirm: true, large: false),
    (hook: 'preexec', bracketed: true, confirm: true, large: true),
  ]) {
    desktopTestWidgets('native paste uses session state $scenario', (
      tester,
    ) async {
      final clipboardText = scenario.large
          ? '第一行\n  second line\n' * 1024
          : '第一行\n  second line';
      final fakeBindings = FakePtyBackend();
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (call) async => call.method == 'Clipboard.getData'
            ? <String, dynamic>{'text': clipboardText}
            : null,
      );
      addTearDown(
        () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.platform,
          null,
        ),
      );
      await _pumpShellScreen(tester, fakeBindings: fakeBindings);
      final container = ProviderScope.containerOf(
        tester.element(find.byType(ShellScreen)),
      );
      fakeBindings.setFrame(1, <String, Object?>{
        'rows': <Object?>[],
        'cursor': <String, Object?>{'row': 0, 'col': 0, 'visible': true},
        'selection': null,
        'viewport_rows': 24,
        'viewport_cols': 80,
        'dirty_ranges': <Object?>[],
        'scrollback_offset': 0,
        'scrollback_max_offset': 0,
        'modes': <String, Object?>{'bracketed_paste': scenario.bracketed},
      });
      if (scenario.hook == 'precmd' || scenario.hook == 'command_finished') {
        fakeBindings.enqueueEvent(
          1,
          const PtyEvent(
            kind: 'shell_hook',
            sessionId: '1',
            payload: <String, Object?>{'hook': 'preexec', 'command': 'vi'},
          ),
        );
      }
      fakeBindings.enqueueEvent(
        1,
        PtyEvent(
          kind: 'shell_hook',
          sessionId: '1',
          payload: <String, Object?>{'hook': scenario.hook, 'command': 'vi'},
        ),
      );
      container.read(terminalRuntimeControllerProvider).refreshSession('1');
      await tester.pump();
      final pending = _dispatchNativeWindowBridge(
        tester,
        const MethodCall('nativePaste'),
      );
      await tester.pumpAndSettle();
      expect(
        find.byKey(const Key('paste-confirmation-dialog')),
        scenario.confirm ? findsOneWidget : findsNothing,
      );
      if (scenario.confirm) {
        expect(fakeBindings.writes, isEmpty);
        await tester.tap(find.widgetWithText(FilledButton, 'Paste'));
        await tester.pumpAndSettle();
      }
      await pending;
      expect(fakeBindings.writes, hasLength(1));
      expect(
        utf8.decode(fakeBindings.writes.single),
        scenario.bracketed ? '\x1b[200~$clipboardText\x1b[201~' : clipboardText,
      );
    });
  }

  desktopTestWidgets('native paste confirms multiline text before sending', (
    tester,
  ) async {
    final clipboardText = [
      '```sh',
      '# literal code, not Markdown',
      'echo ${'long-path/' * 40}',
      for (var i = 0; i < 20; i++) 'echo line $i',
      '```',
    ].join('\n');
    final fakeBindings = FakePtyBackend();
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (methodCall) async {
        if (methodCall.method == 'Clipboard.getData') {
          return <String, dynamic>{'text': clipboardText};
        }
        if (methodCall.method == 'Clipboard.setData') {
          return null;
        }
        return null;
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );

    await _pumpShellScreen(tester, fakeBindings: fakeBindings);

    final pasteFuture = _dispatchNativeWindowBridge(
      tester,
      const MethodCall('nativePaste'),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('paste-confirmation-dialog')), findsOneWidget);
    expect(fakeBindings.writes, isEmpty);
    expect(
      tester
          .widget<TerminalCodePreview>(
            find.byKey(const Key('paste-confirmation-preview')),
          )
          .text,
      clipboardText,
    );
    expect(tester.takeException(), isNull);

    await tester.tap(find.widgetWithText(FilledButton, 'Paste'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));
    await pasteFuture;

    expect(fakeBindings.writes, hasLength(1));
    expect(utf8.decode(fakeBindings.writes.single), contains(clipboardText));
  });

  desktopTestWidgets('local paste config can disable multiline confirmation', (
    tester,
  ) async {
    const clipboardText = 'one\ntwo';
    final fakeBindings = FakePtyBackend();
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (methodCall) async {
        if (methodCall.method == 'Clipboard.getData') {
          return <String, dynamic>{'text': clipboardText};
        }
        if (methodCall.method == 'Clipboard.setData') {
          return null;
        }
        return null;
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );

    await _pumpShellScreen(
      tester,
      fakeBindings: fakeBindings,
      localConfigRepository: _MemoryLocalTerminalConfigRepository(
        const LocalTerminalConfigDocument(
          paste: LocalTerminalPasteConfig(confirmMultilinePaste: false),
        ),
      ),
    );

    await _invokeNativeWindowBridge(tester, const MethodCall('nativePaste'));

    expect(find.byKey(const Key('paste-confirmation-dialog')), findsNothing);
    expect(fakeBindings.writes, hasLength(1));
    expect(utf8.decode(fakeBindings.writes.single), contains(clipboardText));
  });

  desktopTestWidgets('local paste config can force bracketed paste wrapping', (
    tester,
  ) async {
    const clipboardText =
        'safe\x1B[201~echo unsafe\x1B[200~tail\u{009B}200~end\u{009B}201~';
    const sanitizedText = 'safeecho unsafetailend';
    final fakeBindings = FakePtyBackend();
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (methodCall) async {
        if (methodCall.method == 'Clipboard.getData') {
          return <String, dynamic>{'text': clipboardText};
        }
        if (methodCall.method == 'Clipboard.setData') {
          return null;
        }
        return null;
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );

    await _pumpShellScreen(
      tester,
      fakeBindings: fakeBindings,
      localConfigRepository: _MemoryLocalTerminalConfigRepository(
        const LocalTerminalConfigDocument(
          paste: LocalTerminalPasteConfig(
            bracketedPaste: LocalTerminalBracketedPastePolicy.force,
          ),
        ),
      ),
    );

    await _invokeNativeWindowBridge(tester, const MethodCall('nativePaste'));

    expect(
      fakeBindings.writes.single,
      ascii.encode('\x1B[200~') +
          utf8.encode(sanitizedText) +
          ascii.encode('\x1B[201~'),
    );
  });

  desktopTestWidgets('marker-only forced bracketed paste is ignored', (
    tester,
  ) async {
    const clipboardText = '\x1B[200~\x1B[201~\u{009B}200~\u{009B}201~';
    final fakeBindings = FakePtyBackend();
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (methodCall) async {
        if (methodCall.method == 'Clipboard.getData') {
          return <String, dynamic>{'text': clipboardText};
        }
        if (methodCall.method == 'Clipboard.setData') {
          return null;
        }
        return null;
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );

    await _pumpShellScreen(
      tester,
      fakeBindings: fakeBindings,
      localConfigRepository: _MemoryLocalTerminalConfigRepository(
        const LocalTerminalConfigDocument(
          paste: LocalTerminalPasteConfig(
            bracketedPaste: LocalTerminalBracketedPastePolicy.force,
          ),
        ),
      ),
    );

    await _invokeNativeWindowBridge(tester, const MethodCall('nativePaste'));

    expect(fakeBindings.writes, isEmpty);
    expect(fakeBindings.writesBySession, isEmpty);
  });

  desktopTestWidgets(
    'local paste config can force plain paste despite terminal mode',
    (tester) async {
      const clipboardText = 'plain paste';
      final fakeBindings = FakePtyBackend();
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (methodCall) async {
          if (methodCall.method == 'Clipboard.getData') {
            return <String, dynamic>{'text': clipboardText};
          }
          if (methodCall.method == 'Clipboard.setData') {
            return null;
          }
          return null;
        },
      );
      addTearDown(
        () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.platform,
          null,
        ),
      );

      await _pumpShellScreen(
        tester,
        fakeBindings: fakeBindings,
        localConfigRepository: _MemoryLocalTerminalConfigRepository(
          const LocalTerminalConfigDocument(
            paste: LocalTerminalPasteConfig(
              bracketedPaste: LocalTerminalBracketedPastePolicy.plain,
            ),
          ),
        ),
      );
      fakeBindings.setFrame(1, <String, Object?>{
        'rows': <Object?>[],
        'cursor': <String, Object?>{'row': 0, 'col': 0, 'visible': true},
        'selection': null,
        'viewport_rows': 24,
        'viewport_cols': 80,
        'dirty_ranges': <Object?>[],
        'scrollback_offset': 0,
        'scrollback_max_offset': 0,
        'modes': <String, Object?>{'bracketed_paste': true},
      });
      final container = ProviderScope.containerOf(
        tester.element(find.byType(ShellScreen)),
      );
      container.read(terminalRuntimeControllerProvider).refreshSession('1');
      await tester.pump();

      await _invokeNativeWindowBridge(tester, const MethodCall('nativePaste'));

      expect(fakeBindings.writes.single, utf8.encode(clipboardText));
    },
  );

  desktopTestWidgets(
    'command-v uses paste confirmation before sending multiline text',
    (tester) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.macOS;
      addTearDown(() => debugDefaultTargetPlatformOverride = null);

      const clipboardText = 'one\ntwo';
      final fakeBindings = FakePtyBackend();
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (methodCall) async {
          if (methodCall.method == 'Clipboard.getData') {
            return <String, dynamic>{'text': clipboardText};
          }
          if (methodCall.method == 'Clipboard.setData') {
            return null;
          }
          return null;
        },
      );
      addTearDown(
        () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.platform,
          null,
        ),
      );

      await _pumpShellScreen(tester, fakeBindings: fakeBindings);
      await tester.tap(find.byType(TerminalViewport));
      await tester.pump();

      await tester.sendKeyDownEvent(
        LogicalKeyboardKey.metaLeft,
        platform: 'macos',
      );
      await tester.sendKeyDownEvent(LogicalKeyboardKey.keyV, platform: 'macos');
      await tester.sendKeyUpEvent(LogicalKeyboardKey.keyV, platform: 'macos');
      await tester.sendKeyUpEvent(
        LogicalKeyboardKey.metaLeft,
        platform: 'macos',
      );
      await tester.pumpAndSettle();

      debugDefaultTargetPlatformOverride = null;

      expect(
        find.byKey(const Key('paste-confirmation-dialog')),
        findsOneWidget,
      );
      expect(fakeBindings.writes, isEmpty);
    },
  );

  desktopTestWidgets('command-v honors forced bracketed paste wrapping', (
    tester,
  ) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.macOS;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);

    const clipboardText =
        'keyboard\x1B[201~paste\x1B[200~\u{009B}200~safe\u{009B}201~';
    const sanitizedText = 'keyboardpastesafe';
    final fakeBindings = FakePtyBackend();
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (methodCall) async {
        if (methodCall.method == 'Clipboard.getData') {
          return <String, dynamic>{'text': clipboardText};
        }
        if (methodCall.method == 'Clipboard.setData') {
          return null;
        }
        return null;
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );

    await _pumpShellScreen(
      tester,
      fakeBindings: fakeBindings,
      localConfigRepository: _MemoryLocalTerminalConfigRepository(
        const LocalTerminalConfigDocument(
          paste: LocalTerminalPasteConfig(
            bracketedPaste: LocalTerminalBracketedPastePolicy.force,
          ),
        ),
      ),
    );
    await tester.tap(find.byType(TerminalViewport));
    await tester.pump();

    await tester.sendKeyDownEvent(
      LogicalKeyboardKey.metaLeft,
      platform: 'macos',
    );
    await tester.sendKeyDownEvent(LogicalKeyboardKey.keyV, platform: 'macos');
    await tester.sendKeyUpEvent(LogicalKeyboardKey.keyV, platform: 'macos');
    await tester.sendKeyUpEvent(LogicalKeyboardKey.metaLeft, platform: 'macos');
    await tester.pumpAndSettle();

    debugDefaultTargetPlatformOverride = null;

    expect(fakeBindings.writes, hasLength(1));
    expect(
      fakeBindings.writes.single,
      ascii.encode('\x1B[200~') +
          utf8.encode(sanitizedText) +
          ascii.encode('\x1B[201~'),
    );
  });

  desktopTestWidgets('command-v read-only paste does not read clipboard', (
    tester,
  ) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.macOS;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);

    final fakeBindings = FakePtyBackend();
    var clipboardReads = 0;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (methodCall) async {
        if (methodCall.method == 'Clipboard.getData') {
          clipboardReads += 1;
          return <String, dynamic>{'text': 'blocked command-v paste'};
        }
        if (methodCall.method == 'Clipboard.setData') {
          return null;
        }
        return null;
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );

    await _pumpShellScreen(tester, fakeBindings: fakeBindings);
    await _openCommandMenu(tester);
    await tester.ensureVisible(find.byKey(const Key('shell-toggle-read-only')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('shell-toggle-read-only')));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(TerminalViewport));
    await tester.pump();

    await tester.sendKeyDownEvent(
      LogicalKeyboardKey.metaLeft,
      platform: 'macos',
    );
    await tester.sendKeyDownEvent(LogicalKeyboardKey.keyV, platform: 'macos');
    await tester.sendKeyUpEvent(LogicalKeyboardKey.keyV, platform: 'macos');
    await tester.sendKeyUpEvent(LogicalKeyboardKey.metaLeft, platform: 'macos');
    await tester.pumpAndSettle();

    debugDefaultTargetPlatformOverride = null;

    expect(clipboardReads, 0);
    expect(fakeBindings.writes, isEmpty);
  });

  desktopTestWidgets('tab context menu hides pane zoom actions', (
    tester,
  ) async {
    await _pumpShellScreen(tester, fakeBindings: FakePtyBackend());

    await _openTabContextMenu(tester);

    expect(find.text('Zoom active pane'), findsNothing);
    expect(find.text('Unzoom active pane'), findsNothing);
  });

  desktopTestWidgets('tab context menu hides focus pane actions while zoomed', (
    tester,
  ) async {
    await _pumpShellScreen(tester, fakeBindings: FakePtyBackend());

    await _tapTabContextMenuAction(tester, 'Split right');
    await _tapActivePaneZoomAction(tester);

    await _openTabContextMenu(tester);

    expect(find.text('Focus next pane'), findsNothing);
    expect(find.text('Focus previous pane'), findsNothing);
    expect(find.text('Zoom active pane'), findsNothing);
    expect(find.text('Unzoom active pane'), findsNothing);
    expect(
      find.textContaining(
        'Unavailable: Unzoom the active pane to manage other panes.',
      ),
      findsNWidgets(4),
    );
  });

  desktopTestWidgets(
    'modal barriers block native paste and terminal host input',
    (tester) async {
      var clipboardReads = 0;
      final fakeBindings = FakePtyBackend();
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (methodCall) async {
          if (methodCall.method == 'Clipboard.getData') {
            clipboardReads += 1;
            return <String, dynamic>{'text': 'must stay blocked'};
          }
          return null;
        },
      );
      addTearDown(
        () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.platform,
          null,
        ),
      );

      await _pumpShellScreen(tester, fakeBindings: fakeBindings);
      await tester.tap(find.byType(TerminalViewport));
      await tester.pump();
      final shellContext = tester.element(find.byType(ShellScreen));
      unawaited(
        showDialog<void>(
          context: shellContext,
          builder: (context) => const AlertDialog(
            key: Key('terminal-input-blocking-modal'),
            title: Text('Blocking modal'),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final viewport = tester.widget<TerminalViewport>(
        find.byType(TerminalViewport),
      );
      final result = viewport.onHostKeyEvent!(
        const KeyDownEvent(
          physicalKey: PhysicalKeyboardKey.keyX,
          logicalKey: LogicalKeyboardKey.keyX,
          timeStamp: Duration.zero,
        ),
      );
      expect(result, KeyEventResult.handled);

      await _invokeNativeWindowBridge(tester, const MethodCall('nativePaste'));
      expect(clipboardReads, 0);
      expect(fakeBindings.writes, isEmpty);
    },
    variant: TargetPlatformVariant.only(TargetPlatform.macOS),
  );

  desktopTestWidgets(
    'form fields keep command and native paste out of the terminal',
    (tester) async {
      var clipboardText = 'command paste';
      var clipboardReads = 0;
      final fakeBindings = FakePtyBackend();
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (methodCall) async {
          if (methodCall.method == 'Clipboard.getData') {
            clipboardReads += 1;
            return <String, dynamic>{'text': clipboardText};
          }
          return null;
        },
      );
      addTearDown(
        () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.platform,
          null,
        ),
      );

      await _pumpShellScreen(tester, fakeBindings: fakeBindings);
      await _openCommandMenu(tester);
      await tester.ensureVisible(find.text('Defaults & appearance'));
      await tester.tap(find.text('Defaults & appearance'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('defaults-section-appearance')));
      await tester.pumpAndSettle();

      final field = find.byKey(const Key('defaults-terminal-preset-filter'));
      await tester.ensureVisible(field);
      await tester.pumpAndSettle();
      await tester.tap(field);
      await tester.pump();
      final editable = find.descendant(
        of: field,
        matching: find.byType(EditableText),
      );

      await _sendMetaShortcut(tester, LogicalKeyboardKey.keyV);
      expect(
        tester.state<EditableTextState>(editable).textEditingValue.text,
        'command paste',
      );
      expect(fakeBindings.writes, isEmpty);

      await tester.enterText(field, '');
      clipboardText = 'native paste';
      await _invokeNativeWindowBridge(tester, const MethodCall('nativePaste'));
      expect(
        tester.state<EditableTextState>(editable).textEditingValue.text,
        'native paste',
      );
      expect(fakeBindings.writes, isEmpty);
      expect(clipboardReads, 2);
    },
    variant: TargetPlatformVariant.only(TargetPlatform.macOS),
  );

  for (final viaMenu in [false, true]) {
    for (final scenario in [
      'output',
      'history',
      'collapsed history',
      'alternate',
    ]) {
      desktopTestWidgets(
        '${viaMenu ? 'native' : 'command-a'} select all terminal $scenario',
        (tester) async {
          final fakeBindings = FakePtyBackend();
          await _pumpShellScreen(tester, fakeBindings: fakeBindings);
          final alternate = scenario == 'alternate';
          final history = scenario.contains('history');
          final collapsed = scenario == 'collapsed history';
          final lines = List.generate(
            collapsed
                ? 7
                : history
                ? 5
                : 2,
            (index) => 'line $index',
          );
          final start = history ? 1 : 0;
          Map<String, Object?> frame(int first, int count) => {
            'rows': [
              for (var i = 0; i < count; i++)
                {'index': i, 'text': lines[first + i]},
            ],
            'cursor': {'row': 1, 'col': 0, 'visible': true},
            'viewport_rows': count,
            'viewport_cols': 80,
            'viewport_start_row': first,
            'dirty_ranges': [
              {'start': 0, 'end': count},
            ],
            'scrollback_offset': history ? 2 : 0,
            'scrollback_max_offset': history ? 3 : 0,
            'modes': {'alternate_screen': alternate},
          };
          final visible = frame(start, 2);
          // Source history may be longer than the projected/folded scrollbar.
          // Alternate screens must ignore any primary-buffer history metadata.
          if (collapsed || alternate) {
            visible['global_bottom_row'] = alternate ? 99 : lines.length - 1;
          }
          fakeBindings.setFrame(1, visible);
          fakeBindings.selectionFrames['1'] = frame(0, lines.length);
          final container = ProviderScope.containerOf(
            tester.element(find.byType(ShellScreen)),
          );
          container.read(terminalRuntimeControllerProvider).refreshSession('1');
          await tester.pump();
          await tester.tap(find.byType(TerminalViewport));
          await tester.pump();
          final viewport = tester.widget<TerminalViewport>(
            find.byType(TerminalViewport),
          );
          fakeBindings.writes.clear();
          if (viaMenu) {
            await _invokeNativeWindowBridge(
              tester,
              const MethodCall('nativeSelectAll'),
            );
          } else {
            await _sendMetaShortcut(tester, LogicalKeyboardKey.keyA);
          }
          final selection = viewport.selectionController.selection!;
          expect(selection.startRow, 0);
          expect(selection.startCol, 0);
          expect(selection.endRow, lines.length - 1);
          expect(selection.endCol, 80);
          expect(viewport.selectionController.isBlockSelection, isFalse);
          expect(fakeBindings.writes, isEmpty);

          String? copied;
          tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
            SystemChannels.platform,
            (call) async {
              if (call.method == 'Clipboard.setData') {
                copied = (call.arguments as Map)['text'] as String;
              }
              return null;
            },
          );
          addTearDown(
            () => tester.binding.defaultBinaryMessenger
                .setMockMethodCallHandler(SystemChannels.platform, null),
          );
          await _sendMetaShortcut(tester, LogicalKeyboardKey.keyC);
          expect(copied, lines.join('\n'));
          expect(fakeBindings.selectionTextCalls.last[1], {
            'start_row': 0,
            'start_col': 0,
            'end_row': lines.length - 1,
            'end_col': 80,
            'block': false,
          });
          expect(fakeBindings.writes, isEmpty);
        },
        variant: TargetPlatformVariant.only(TargetPlatform.macOS),
      );
    }
  }

  desktopTestWidgets(
    'control-a retains shell beginning-of-line behavior',
    (tester) async {
      final fakeBindings = FakePtyBackend();
      await _pumpShellScreen(tester, fakeBindings: fakeBindings);
      await tester.tap(find.byType(TerminalViewport));
      await tester.pump();
      final viewport = tester.widget<TerminalViewport>(
        find.byType(TerminalViewport),
      );
      final before = viewport.selectionController.selection;
      fakeBindings.writes.clear();
      await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await tester.sendKeyDownEvent(LogicalKeyboardKey.keyA);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.keyA);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
      await tester.pump();
      expect(fakeBindings.writes, [
        [0x01],
      ]);
      expect(viewport.selectionController.selection, same(before));
    },
    variant: TargetPlatformVariant.only(TargetPlatform.macOS),
  );

  desktopTestWidgets(
    'native select all targets the focused form field',
    (tester) async {
      final fakeBindings = FakePtyBackend();
      await _pumpShellScreen(tester, fakeBindings: fakeBindings);
      await _openCommandMenu(tester);
      await tester.ensureVisible(find.text('Defaults & appearance'));
      await tester.tap(find.text('Defaults & appearance'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('defaults-section-appearance')));
      await tester.pumpAndSettle();

      final field = find.byKey(const Key('defaults-terminal-preset-filter'));
      await tester.ensureVisible(field);
      await tester.enterText(field, 'select this text');
      final editable = find.descendant(
        of: field,
        matching: find.byType(EditableText),
      );
      final state = tester.state<EditableTextState>(editable);
      state.userUpdateTextEditingValue(
        state.textEditingValue.copyWith(
          selection: const TextSelection.collapsed(offset: 4),
        ),
        SelectionChangedCause.keyboard,
      );

      await _invokeNativeWindowBridge(
        tester,
        const MethodCall('nativeSelectAll'),
      );

      expect(
        state.textEditingValue.selection,
        const TextSelection(baseOffset: 0, extentOffset: 16),
      );
      expect(fakeBindings.writes, isEmpty);
    },
    variant: TargetPlatformVariant.only(TargetPlatform.macOS),
  );

  desktopTestWidgets(
    'command-v pastes into the open search field instead of the terminal',
    (tester) async {
      const clipboardText = 'needle';
      var clipboardReads = 0;
      final fakeBindings = FakePtyBackend();
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (methodCall) async {
          if (methodCall.method == 'Clipboard.getData') {
            clipboardReads += 1;
            return <String, dynamic>{'text': clipboardText};
          }
          if (methodCall.method == 'Clipboard.setData') {
            return null;
          }
          return null;
        },
      );
      addTearDown(
        () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.platform,
          null,
        ),
      );

      await _pumpShellScreen(tester, fakeBindings: fakeBindings);
      await tester.tap(find.byType(TerminalViewport));
      await tester.pump();
      await _sendMetaShortcut(tester, LogicalKeyboardKey.keyF);

      expect(find.byKey(const Key('terminal-search-field')), findsOneWidget);

      await _sendMetaShortcut(tester, LogicalKeyboardKey.keyV);

      final searchField = tester.widget<TextField>(
        find.byKey(const Key('terminal-search-field')),
      );
      expect(searchField.controller?.text, clipboardText);
      expect(fakeBindings.writes, isEmpty);
      expect(clipboardReads, 1);
    },
    variant: TargetPlatformVariant.only(TargetPlatform.macOS),
  );

  desktopTestWidgets(
    'native paste menu pastes into the open search field instead of the terminal',
    (tester) async {
      const clipboardText = 'native needle';
      var clipboardReads = 0;
      final fakeBindings = FakePtyBackend();
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (methodCall) async {
          if (methodCall.method == 'Clipboard.getData') {
            clipboardReads += 1;
            return <String, dynamic>{'text': clipboardText};
          }
          if (methodCall.method == 'Clipboard.setData') {
            return null;
          }
          return null;
        },
      );
      addTearDown(
        () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.platform,
          null,
        ),
      );

      await _pumpShellScreen(tester, fakeBindings: fakeBindings);
      await tester.tap(find.byType(TerminalViewport));
      await tester.pump();
      await _sendMetaShortcut(tester, LogicalKeyboardKey.keyF);

      expect(find.byKey(const Key('terminal-search-field')), findsOneWidget);

      await _invokeNativeWindowBridge(tester, const MethodCall('nativePaste'));

      final searchField = tester.widget<TextField>(
        find.byKey(const Key('terminal-search-field')),
      );
      expect(searchField.controller?.text, clipboardText);
      expect(fakeBindings.writes, isEmpty);
      expect(clipboardReads, 1);
    },
    variant: TargetPlatformVariant.only(TargetPlatform.macOS),
  );

  desktopTestWidgets(
    'tab context menu disables split actions while pane is zoomed',
    (tester) async {
      await _pumpShellScreen(tester, fakeBindings: FakePtyBackend());

      await _tapTabContextMenuAction(tester, 'Split right');
      await _tapActivePaneZoomAction(tester);

      await _openTabContextMenu(tester);

      expect(find.text('Split right'), findsOneWidget);
      expect(find.text('Split down'), findsOneWidget);
      expect(
        find.textContaining(
          'Unavailable: Unzoom the active pane to manage other panes.',
        ),
        findsNWidgets(4),
      );

      expect(find.byType(TerminalViewport), findsOneWidget);
    },
  );

  desktopTestWidgets(
    'tab context menu can reopen the most recently closed split pane',
    (tester) async {
      await _pumpShellScreen(tester, fakeBindings: FakePtyBackend());

      await _openTabContextMenu(tester);
      expect(find.text('Reopen closed pane'), findsOneWidget);
      expect(
        find.textContaining(
          'No recently closed pane is available for this tab.',
        ),
        findsOneWidget,
      );
      await tester.tapAt(const Offset(20, 20));
      await tester.pumpAndSettle();

      await _tapTabContextMenuAction(tester, 'Split right');

      final container = ProviderScope.containerOf(
        tester.element(find.byType(ShellScreen)),
      );
      final splitState = container.read(sessionControllerProvider);
      final closedSessionId = splitState.activeSessionId!;
      final retainedSessionId = splitState.tabs.single.effectivePanes
          .firstWhere((pane) => pane.sessionId != closedSessionId)
          .sessionId;

      await tester.tap(
        find.byKey(Key('shell-pane-action-more-$closedSessionId')),
      );
      await tester.pumpAndSettle();
      final closePane = find.byKey(
        Key('shell-pane-menu-closePane-$closedSessionId'),
      );
      await tester.ensureVisible(closePane);
      await tester.pumpAndSettle();
      await tester.tap(closePane);
      await tester.pumpAndSettle();

      expect(find.byType(TerminalViewport), findsOneWidget);
      expect(
        container.read(sessionControllerProvider).activeSessionId,
        retainedSessionId,
      );

      await _tapTabContextMenuAction(tester, 'Reopen closed pane');

      final reopenedState = container.read(sessionControllerProvider);
      final reopenedSessionId = reopenedState.activeSessionId!;
      expect(reopenedSessionId, isNot(closedSessionId));
      expect(reopenedState.tabs.single.effectivePanes, hasLength(2));
      expect(find.byType(TerminalViewport), findsNWidgets(2));
      expect(find.byKey(Key('shell-pane-$retainedSessionId')), findsOneWidget);
      expect(find.byKey(Key('shell-pane-$reopenedSessionId')), findsOneWidget);
      expect(find.byKey(Key('shell-pane-$closedSessionId')), findsNothing);
    },
  );

  desktopTestWidgets(
    'split tab semantics describe pane signals and new output',
    (tester) async {
      final fakeBindings = FakePtyBackend();
      await _pumpShellScreen(tester, fakeBindings: fakeBindings);

      await _tapTabContextMenuAction(tester, 'Split right');

      final container = ProviderScope.containerOf(
        tester.element(find.byType(ShellScreen)),
      );
      final splitState = container.read(sessionControllerProvider);
      final tab = splitState.tabs.single;
      final activeSessionId = splitState.activeSessionId!;
      final inactiveSessionId = tab.effectivePanes
          .firstWhere((pane) => pane.sessionId != activeSessionId)
          .sessionId;

      fakeBindings.enqueueEvent(
        inactiveSessionId,
        PtyEvent(
          kind: 'session_badge',
          sessionId: inactiveSessionId,
          payload: const <String, Object?>{'text': 'Deploy'},
        ),
      );
      fakeBindings.enqueueEvent(
        inactiveSessionId,
        PtyEvent(
          kind: 'session_progress',
          sessionId: inactiveSessionId,
          payload: const <String, Object?>{
            'source': 'osc934',
            'named': true,
            'action': 'set',
            'id': 'deploy',
            'state': 'normal',
            'percent': 42,
            'label': 'Deploy',
          },
        ),
      );
      fakeBindings.enqueueEvent(
        inactiveSessionId,
        PtyEvent(
          kind: 'session_notification',
          sessionId: inactiveSessionId,
          payload: const <String, Object?>{
            'source': 'osc777',
            'title': 'Deploy',
            'message': 'Inactive pane done',
          },
        ),
      );
      fakeBindings.setFrame(inactiveSessionId, <String, Object?>{
        'rows': <Object?>[
          <String, Object?>{
            'index': 0,
            'text': 'inactive pane output',
            'style_runs': <Object?>[],
          },
        ],
        'cursor': <String, Object?>{'row': 0, 'col': 20, 'visible': true},
        'selection': null,
        'viewport_rows': 24,
        'viewport_cols': 80,
        'dirty_ranges': <Object?>[
          <String, Object?>{'start': 0, 'end': 1},
        ],
        'scrollback_offset': 0,
        'scrollback_max_offset': 0,
      });
      container
          .read(terminalRuntimeControllerProvider)
          .refreshSession(inactiveSessionId);
      await tester.pump(const Duration(milliseconds: 40));

      final semantics = tester.getSemantics(
        find.bySemanticsIdentifier('shell-tab-${tab.sessionId}'),
      );
      expect(semantics.label, contains('badge Deploy from inactive pane'));
      expect(
        semantics.label,
        contains('terminal progress: DEPLOY 42% from inactive pane'),
      );
      expect(semantics.label, contains('plus 1 other pane signal'));
      expect(semantics.label, contains('new output in split pane'));
    },
  );

  desktopTestWidgets(
    'shell coalesces rapid window-width changes into the final terminal resize',
    (tester) async {
      tester.view.devicePixelRatio = 2.0;
      tester.view.physicalSize = const Size(1600, 1200);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);

      final fakeBindings = FakePtyBackend();
      await _pumpShellScreen(tester, fakeBindings: fakeBindings);
      final initialResizeCount = fakeBindings.resizeCalls.length;

      tester.view.physicalSize = const Size(1480, 1200);
      await tester.pump();
      tester.view.physicalSize = const Size(1320, 1200);
      await tester.pump(const Duration(milliseconds: 120));

      expect(fakeBindings.resizeCalls.length, initialResizeCount);

      await tester.pump(const Duration(milliseconds: 260));

      final renderObject = tester.allRenderObjects
          .whereType<RenderTerminalViewport>()
          .last;
      final resizeCall = fakeBindings.resizeCalls.last;

      expect(fakeBindings.resizeCalls.length, initialResizeCount + 1);
      expect(
        resizeCall[1],
        (renderObject.size.width / renderObject.debugCellSize.width).floor(),
      );
      expect(
        resizeCall[2],
        (renderObject.size.height / renderObject.debugCellSize.height).floor(),
      );
      expect(
        resizeCall[3],
        (renderObject.size.width * tester.view.devicePixelRatio).round(),
      );
      expect(
        resizeCall[4],
        (renderObject.size.height * tester.view.devicePixelRatio).round(),
      );
    },
  );

  desktopTestWidgets(
    'split panes each commit their debounced terminal resize',
    (tester) async {
      tester.view.devicePixelRatio = 2.0;
      tester.view.physicalSize = const Size(1600, 1200);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);

      final fakeBindings = FakePtyBackend();
      await _pumpShellScreen(tester, fakeBindings: fakeBindings);

      await _openTabContextMenu(tester);
      await tester.tap(find.text('Split right'));
      await tester.pumpAndSettle();
      await tester.pump(const Duration(milliseconds: 260));
      await tester.pumpAndSettle();

      final initialResizeCount = fakeBindings.resizeCalls.length;

      tester.view.physicalSize = const Size(1480, 1200);
      await tester.pump();
      tester.view.physicalSize = const Size(1320, 1200);
      await tester.pump(const Duration(milliseconds: 120));

      expect(fakeBindings.resizeCalls.length, initialResizeCount);

      await tester.pump(const Duration(milliseconds: 260));

      final resizeCalls = fakeBindings.resizeCalls
          .skip(initialResizeCount)
          .toList(growable: false);
      expect(resizeCalls.map((call) => call[0]), unorderedEquals(<int>[1, 2]));

      for (final sessionId in const <String>['1', '2']) {
        final renderObject = _renderTerminalViewportForPane(tester, sessionId);
        final resizeCall = resizeCalls.singleWhere(
          (call) => call[0] == int.parse(sessionId),
        );
        expect(
          resizeCall[1],
          (renderObject.size.width / renderObject.debugCellSize.width).floor(),
        );
        expect(
          resizeCall[2],
          (renderObject.size.height / renderObject.debugCellSize.height)
              .floor(),
        );
        expect(
          resizeCall[3],
          (renderObject.size.width * tester.view.devicePixelRatio).round(),
        );
        expect(
          resizeCall[4],
          (renderObject.size.height * tester.view.devicePixelRatio).round(),
        );
      }
    },
  );

  desktopTestWidgets(
    'terminal focus alone does not show the shell layout cue',
    (tester) async {
      await _pumpShellScreen(tester, fakeBindings: FakePtyBackend());

      await tester.tap(find.byType(TerminalViewport));
      await tester.pump();

      expect(find.byKey(const Key('shell-layout-focus-cue')), findsNothing);
    },
  );

  desktopTestWidgets(
    'shell passes theme-aware terminal colors into the viewport',
    (tester) async {
      final fakeBindings = FakePtyBackend();
      await _pumpShellScreen(
        tester,
        fakeBindings: fakeBindings,
        themeMode: ThemeMode.light,
      );

      var renderObject = tester.allRenderObjects
          .whereType<RenderTerminalViewport>()
          .last;
      expect(
        renderObject.debugColors.canvasBackground.toARGB32(),
        ThemeData.light().colorScheme.surfaceContainerLowest.toARGB32(),
      );
      expect(
        renderObject.debugColors.foreground.toARGB32(),
        ThemeData.light().colorScheme.onSurface.toARGB32(),
      );

      await _pumpShellScreen(
        tester,
        fakeBindings: fakeBindings,
        themeMode: ThemeMode.dark,
      );
      renderObject = tester.allRenderObjects
          .whereType<RenderTerminalViewport>()
          .last;
      expect(
        renderObject.debugColors.canvasBackground.toARGB32(),
        ThemeData.dark().colorScheme.surfaceContainerLowest.toARGB32(),
      );
      expect(
        renderObject.debugColors.foreground.toARGB32(),
        ThemeData.dark().colorScheme.onSurface.toARGB32(),
      );
    },
  );

  desktopTestWidgets(
    'closing the command palette twice restores input quietly each time',
    (tester) async {
      final fakeBindings = FakePtyBackend();

      await _pumpShellScreen(tester, fakeBindings: fakeBindings);

      await tester.tap(find.byType(TerminalViewport));
      await tester.pump();
      expect(find.byKey(const Key('shell-layout-focus-cue')), findsNothing);

      final container = ProviderScope.containerOf(
        tester.element(find.byType(ShellScreen)),
      );
      final firstSession = container
          .read(sessionControllerProvider)
          .activeSessionId;
      await _tapCommandMenuAction(tester, const Key('shell-top-new-tab'));
      await _chooseDefaultLocalSession(tester);
      final activeSession = container
          .read(sessionControllerProvider)
          .activeSessionId;
      expect(activeSession, isNotNull);
      expect(activeSession, isNot(firstSession));

      for (var visit = 0; visit < 2; visit++) {
        await _openCommandMenu(tester);
        await tester.tap(find.byTooltip('Close command palette'));
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('shell-layout-focus-cue')), findsNothing);
        final writes = fakeBindings.writes.length;
        await tester.sendKeyEvent(LogicalKeyboardKey.keyV, platform: 'macos');
        await tester.pump();
        expect(fakeBindings.writes.length, writes + 1);
        expect(fakeBindings.writes.last, 'v'.codeUnits);
        expect(fakeBindings.writesBySession.last.key, activeSession);
      }
    },
  );

  desktopTestWidgets(
    'closing defaults restores keyboard input without a return cue',
    (tester) async {
      final fakeBindings = FakePtyBackend();

      await _pumpShellScreen(tester, fakeBindings: fakeBindings);

      await tester.tap(find.byType(TerminalViewport));
      await tester.pump();

      await _openCommandMenu(tester);
      await tester.ensureVisible(find.text('Defaults & appearance'));
      await tester.tap(find.text('Defaults & appearance'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Close defaults'));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('shell-layout-focus-cue')), findsNothing);

      final writes = fakeBindings.writes.length;
      await tester.sendKeyEvent(LogicalKeyboardKey.keyV, platform: 'macos');
      await tester.pump();

      expect(fakeBindings.writes.length, writes + 1);
      expect(fakeBindings.writes.last, 'v'.codeUnits);
    },
  );
}
