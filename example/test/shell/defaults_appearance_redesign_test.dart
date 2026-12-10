import 'dart:async';

import 'package:app/data/configuration/data_api_configuration.dart';
import 'package:app/data/configuration/data_api_configuration_repository.dart';
import 'package:app/data/configuration/oauth_sign_in_panel.dart';
import 'package:app/data/services/portable_master_key.dart';
import 'package:app/features/ai/ai_models.dart';
import 'package:app/features/ai/ai_settings.dart';
import 'package:app/features/config/local_terminal_config_models.dart';
import 'package:app/features/preferences/app_preferences_models.dart';
import 'package:app/features/profiles/profile_models.dart';
import 'package:app/features/shell/defaults_appearance_dialog.dart';
import 'package:app/ui/components/app_dropdown_form_field.dart';
import 'package:app/ui/foundation/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ianvs_terminal/ianvs_terminal.dart' as terminal;
import 'package:sign_in_with_apple/sign_in_with_apple.dart';

import '../ai/terminal_ai_test.dart' show MemoryAiStore;

class _LoadingAiStore implements AiConfigurationStore {
  final pending = Completer<AiConfiguration?>();
  @override
  Future<AiConfiguration?> read() => pending.future;
  @override
  Future<void> write(AiConfiguration? value) async {}
}

void main() {
  testWidgets(
    'phone typography stays fixed while tablet settings keep text scaling',
    (tester) async {
      for (final size in [const Size(390, 844), const Size(1024, 768)]) {
        await _pumpDefaultsDialog(
          tester,
          surfaceSize: size,
          platform: TargetPlatform.iOS,
          textScale: 2,
        );
        final context = tester.element(
          find.byKey(const Key('defaults-dialog')),
        );
        expect(
          MediaQuery.textScalerOf(context).scale(14),
          size.shortestSide < 600 ? 14 : 28,
        );
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox.shrink());
      }
    },
  );

  testWidgets('remote sync keeps its primary footer action beside cancel', (
    tester,
  ) async {
    await _pumpDefaultsDialog(
      tester,
      surfaceSize: const Size(1280, 900),
      openDataServiceInitially: true,
    );
    await tester.tap(find.byKey(const Key('data-api-remote')));
    await tester.pumpAndSettle();
    final save = find.byKey(const Key('defaults-save'));
    final cancel = find.byKey(const Key('defaults-cancel'));
    expect(save.hitTestable(), findsOneWidget);
    expect(tester.getCenter(save).dy, closeTo(tester.getCenter(cancel).dy, 1));
    expect(
      tester.getRect(save).left,
      greaterThan(tester.getRect(cancel).right),
    );
    expect(tester.takeException(), isNull);
  });
  testWidgets('settings search finds section content and can be cleared', (
    tester,
  ) async {
    await _pumpDefaultsDialog(tester, surfaceSize: const Size(1280, 900));
    await tester.enterText(
      find.byKey(const Key('defaults-settings-search')),
      'preset',
    );
    await tester.pump();
    expect(
      find.byKey(const Key('defaults-section-appearance')),
      findsOneWidget,
    );
    expect(find.byKey(const Key('defaults-section-general')), findsNothing);
    await tester.enterText(
      find.byKey(const Key('defaults-settings-search')),
      '',
    );
    await tester.pump();
    expect(find.byKey(const Key('defaults-section-general')), findsOneWidget);
  });

  for (final platform in [TargetPlatform.iOS, TargetPlatform.macOS]) {
    testWidgets('AI opens directly from top-level settings on $platform', (
      tester,
    ) async {
      final settings = AiSettingsController(MemoryAiStore(null));
      await settings.loaded;
      addTearDown(settings.dispose);
      await _pumpDefaultsDialogLauncher(
        tester,
        profiles: [],
        configuredDefaultProfileId: null,
        effectiveDefaultProfileId: null,
        aiSettings: settings,
        platform: platform,
        onSelection: (_) {},
      );
      final entry = find.byKey(const Key('defaults-ai-settings'));
      expect(entry.hitTestable(), findsOneWidget);
      if (platform == TargetPlatform.iOS) {
        expect(
          find.descendant(
            of: find.byKey(const Key('defaults-mobile-sections')),
            matching: entry,
          ),
          findsOneWidget,
        );
      } else {
        await tester.tap(find.byKey(const Key('defaults-section-data')));
        await tester.pumpAndSettle();
        expect(entry.hitTestable(), findsOneWidget);
      }
      final dialogCount = find.byType(Dialog).evaluate().length;
      await tester.tap(entry);
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('ai-settings-dialog')), findsOneWidget);
      expect(find.byType(Dialog), findsNWidgets(dialogCount));
      expect(find.byType(AlertDialog), findsNothing);
      expect(tester.takeException(), isNull);
    });
  }
  for (final platform in [TargetPlatform.iOS, TargetPlatform.macOS]) {
    testWidgets(
      'account stays visible until successful sign out on $platform',
      (tester) async {
        final manager = _AccountManager();
        await _pumpDefaultsDialog(
          tester,
          surfaceSize: platform == TargetPlatform.iOS
              ? const Size(390, 844)
              : const Size(1280, 1000),
          platform: platform,
          openDataServiceInitially: true,
          dataApiConfiguration: manager.configuration,
          accountManager: manager,
        );
        final method = find.byKey(const Key('data-api-auth-method'));
        // The OAuth panel owns identity acquisition; exercise the settings
        // handoff with the resulting ephemeral request rather than native UI.
        final panel = tester.widget<OAuthSignInPanel>(
          find.byType(OAuthSignInPanel),
        );
        await panel.onAuthenticated!(
          DataApiRemoteLoginRequest.apple(
            baseUri: Uri.parse('https://example.test'),
            encryptionKey: 'encryption-key-material',
          ),
        );
        await tester.pumpAndSettle();
        expect(manager.lastRequest?.useApple, isTrue);
        expect(
          find.byKey(const Key('data-api-account-status')),
          findsOneWidget,
        );
        expect(find.text('historical'), findsOneWidget);
        expect(method, findsNothing);
        expect(find.byKey(const Key('data-api-remote-password')), findsNothing);
        expect(find.byType(SignInWithAppleButton), findsNothing);
        // Reopening settings reads the persisted account, never a fresh login form.
        await tester.pumpWidget(const SizedBox.shrink());
        await _pumpDefaultsDialog(
          tester,
          surfaceSize: const Size(1280, 1000),
          platform: platform,
          openDataServiceInitially: true,
          dataApiConfiguration: manager.configuration,
          accountManager: manager,
        );
        expect(find.text('historical'), findsOneWidget);
        manager.failSignOut = true;
        final logout = find.byKey(const Key('data-api-sign-out'));
        await tester.ensureVisible(logout);
        await tester.tap(logout);
        await tester.pumpAndSettle();
        expect(find.text('historical'), findsOneWidget);
        expect(method, findsNothing);
        manager.failSignOut = false;
        await tester.tap(logout);
        await tester.pumpAndSettle();
        expect(manager.account, isNull);
        expect(method, findsNothing);
        expect(find.byKey(const Key('data-api-account-status')), findsNothing);
        expect(find.byKey(const Key('data-api-remote-password')), findsNothing);
        expect(find.byType(OAuthSignInPanel), findsOneWidget);
        expect(find.byType(SignInWithAppleButton), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
      variant: TargetPlatformVariant.only(platform),
    );
  }

  testWidgets(
    'OAuth starts with provider choices before exposing account linking credentials',
    (tester) async {
      await _pumpDefaultsDialog(
        tester,
        surfaceSize: const Size(1280, 1000),
        platform: TargetPlatform.iOS,
        openDataServiceInitially: true,
        dataApiConfiguration: DataApiConfiguration.remote(
          'https://example.test',
        ),
      );
      expect(find.byKey(const Key('data-api-auth-method')), findsNothing);
      expect(find.byKey(const Key('data-api-remote-password')), findsNothing);
      expect(find.byType(OAuthSignInPanel), findsOneWidget);
      expect(find.byType(SignInWithAppleButton), findsOneWidget);
      expect(find.text('Sign in with Google'), findsOneWidget);
      expect(find.text('Link with username and password'), findsNothing);
      expect(tester.takeException(), isNull);
    },
    variant: const TargetPlatformVariant({
      TargetPlatform.iOS,
      TargetPlatform.macOS,
    }),
  );

  testWidgets(
    'data settings keep key storage details out of the account panel',
    (tester) async {
      await _pumpDefaultsDialog(
        tester,
        surfaceSize: const Size(390, 844),
        platform: TargetPlatform.iOS,
        masterKeyRepository: PortableMasterKeyRepository(
          storage:
              const FlutterSecurePortableMasterKeyStorage.iosPrdDeviceOnly(),
          allowLegacyMigration: false,
        ),
        openDataServiceInitially: true,
        dataApiConfiguration: DataApiConfiguration.remote(
          'https://example.test',
        ),
      );

      final dataPanel = find.byKey(const Key('defaults-data-api-panel'));
      expect(
        find.descendant(
          of: dataPanel,
          matching: find.textContaining("this device's Keychain"),
        ),
        findsNothing,
      );
      expect(
        find.descendant(
          of: dataPanel,
          matching: find.textContaining('local file'),
        ),
        findsNothing,
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('AI settings distinguishes loading from unreadable configuration', (
    tester,
  ) async {
    final store = _LoadingAiStore();
    final settings = AiSettingsController(store);
    addTearDown(settings.dispose);
    await _pumpDefaultsDialogLauncher(
      tester,
      profiles: [],
      configuredDefaultProfileId: null,
      effectiveDefaultProfileId: null,
      aiSettings: settings,
      onSelection: (_) {},
    );
    expect(find.byKey(const Key('defaults-ai-settings')), findsOneWidget);
    expect(
      find.byKey(const Key('defaults-ai-connection-status')),
      findsNothing,
    );
    store.pending.completeError(StateError('unreadable fixture'));
    await tester.pumpAndSettle();
    expect(
      find.text(
        'Saved configuration could not be read. Terminal features remain available.',
      ),
      findsNothing,
    );
    expect(
      find.text('Not configured. Terminal features work independently.'),
      findsNothing,
    );
    await tester.tap(find.byKey(const Key('defaults-ai-settings')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('ai-settings-dialog')), findsOneWidget);
    expect(
      find.textContaining('Could not access saved configuration'),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'AI settings status follows saved configuration, not cancelled edits',
    (tester) async {
      final store = MemoryAiStore(null);
      final settings = AiSettingsController(store);
      await settings.loaded;
      addTearDown(settings.dispose);
      final profile = defaultTerminalProfile();
      DefaultsAndAppearanceSelection? selection;
      await _pumpDefaultsDialogLauncher(
        tester,
        profiles: [profile],
        configuredDefaultProfileId: profile.id,
        effectiveDefaultProfileId: profile.id,
        aiSettings: settings,
        onSelection: (value) => selection = value,
      );
      await tester.ensureVisible(
        find.byKey(const Key('defaults-terminal-mode-options')),
      );
      await tester.tap(find.byKey(const Key('defaults-terminal-mode-options')));
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(const Key('default-terminal-mode-normal')).last,
      );
      await tester.pumpAndSettle();
      final entry = find.byKey(const Key('defaults-ai-settings'));
      const missing = 'Official service';
      expect(find.text(missing), findsNothing);
      await tester.tap(entry);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('ai-custom-connection')));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.byKey(const Key('ai-use-mock')));
      await tester.tap(find.byKey(const Key('ai-use-mock')));
      await tester.tap(find.byKey(const Key('ai-save-settings')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('defaults-dialog')), findsNothing);
      expect(selection, isNotNull);
      expect(selection!.preferredTerminalMode, TerminalViewMode.normal);
      await tester.tap(find.byKey(const Key('open-defaults-profile-test')));
      await tester.pumpAndSettle();
      await tester.tap(entry);
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const Key('ai-model')),
        'unsaved-model',
      );
      await tester.tap(
        find.descendant(
          of: find.byKey(const Key('ai-settings-dialog')),
          matching: find.text('Cancel'),
        ),
      );
      await tester.pumpAndSettle();
      expect(settings.configuration!.model, 'trail-mock');
      expect(find.byKey(const Key('defaults-dialog')), findsNothing);
      expect(selection, isNull);
      await tester.tap(find.byKey(const Key('open-defaults-profile-test')));
      await tester.pumpAndSettle();
      await tester.tap(entry);
      await tester.pumpAndSettle();
      store.fail = true;
      await tester.tap(find.text('Use official service'));
      await tester.pumpAndSettle();
      expect(settings.configuration!.model, 'trail-mock');
      expect(
        find.text(
          'Could not remove configuration. Your saved configuration is unchanged.',
        ),
        findsOneWidget,
      );
      expect(find.byKey(const Key('ai-settings-dialog')), findsOneWidget);
      store.fail = false;
      await tester.tap(find.byKey(const Key('ai-remove-settings')));
      await tester.pumpAndSettle();
      expect(settings.configuration, isNull);
      expect(find.byKey(const Key('ai-settings-dialog')), findsOneWidget);
      expect(find.text('Official AI service'), findsOneWidget);
      expect(find.byKey(const Key('ai-custom-connection')), findsOneWidget);
      expect(find.text(missing), findsNothing);
      expect(find.text('trail-local-mock'), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('AI official save uses the settings confirmation exit', (
    tester,
  ) async {
    final settings = AiSettingsController(MemoryAiStore(null));
    await settings.loaded;
    addTearDown(settings.dispose);
    DefaultsAndAppearanceSelection? selection;
    await _pumpDefaultsDialogLauncher(
      tester,
      profiles: [],
      configuredDefaultProfileId: null,
      effectiveDefaultProfileId: null,
      aiSettings: settings,
      onSelection: (value) => selection = value,
    );
    await tester.tap(find.byKey(const Key('defaults-ai-settings')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('ai-save-official')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('defaults-dialog')), findsNothing);
    expect(selection, isNotNull);
    expect(tester.takeException(), isNull);
  });

  for (final save in [true, false]) {
    testWidgets(
      'platform terminal preference stages and ${save ? 'saves' : 'cancels'} explicitly',
      (tester) async {
        final profile = defaultTerminalProfile();
        DefaultsAndAppearanceSelection? selection;
        await _pumpDefaultsDialogLauncher(
          tester,
          profiles: [profile],
          configuredDefaultProfileId: profile.id,
          effectiveDefaultProfileId: profile.id,
          preferredTerminalMode: TerminalViewMode.blocks,
          onSelection: (value) => selection = value,
        );
        final modes = find.byKey(const Key('defaults-terminal-mode-options'));
        await tester.ensureVisible(modes);
        await tester.tap(modes);
        await tester.pumpAndSettle();
        await tester.tap(
          find.byKey(const Key('default-terminal-mode-platform')).last,
        );
        await tester.pumpAndSettle();
        expect(find.text('Follow platform default'), findsOneWidget);
        expect(find.text('Unsaved changes'), findsOneWidget);
        expect(selection, isNull);
        await tester.tap(
          find.byKey(Key(save ? 'defaults-save' : 'defaults-cancel')),
        );
        await tester.pumpAndSettle();
        if (save) {
          expect(selection, isNotNull);
          expect(selection!.preferredTerminalMode, isNull);
          expect(selection!.themeMode, TerminalThemeMode.system);
        } else {
          expect(selection, isNull);
        }
      },
    );
  }

  testWidgets('preferred terminal mode saves independently', (tester) async {
    final profile = defaultTerminalProfile();
    DefaultsAndAppearanceSelection? selection;
    await _pumpDefaultsDialogLauncher(
      tester,
      profiles: [profile],
      configuredDefaultProfileId: profile.id,
      effectiveDefaultProfileId: profile.id,
      onSelection: (value) => selection = value,
    );
    final modes = find.byKey(const Key('defaults-terminal-mode-options'));
    await tester.ensureVisible(modes);
    await tester.tap(modes);
    await tester.pumpAndSettle();
    await tester.tap(
      find.byKey(const Key('default-terminal-mode-blocks')).last,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('defaults-save')));
    await tester.pumpAndSettle();
    expect(selection?.preferredTerminalMode, TerminalViewMode.blocks);
  });
  testWidgets('global SSH switches save independently', (tester) async {
    final profile = defaultTerminalProfile();
    DefaultsAndAppearanceSelection? selection;
    await _pumpDefaultsDialogLauncher(
      tester,
      profiles: [profile],
      configuredDefaultProfileId: profile.id,
      effectiveDefaultProfileId: profile.id,
      onSelection: (value) => selection = value,
    );
    final wrapper = find.byKey(const Key('defaults-ssh-wrapper'));
    final injection = find.byKey(const Key('defaults-ssh-auto-inject'));
    await tester.ensureVisible(wrapper);
    await tester.tap(wrapper);
    await tester.pump();
    expect(tester.widget<SwitchListTile>(injection).value, isTrue);
    await tester.tap(find.byKey(const Key('defaults-save')));
    await tester.pumpAndSettle();
    expect(selection?.sshWrapper, isFalse);
    expect(selection?.sshAutoInject, isTrue);
  });
  testWidgets('shortcut empty results keep the list width', (tester) async {
    await _pumpDefaultsDialog(tester, surfaceSize: const Size(1200, 900));
    await tester.tap(find.byKey(const Key('defaults-section-shortcuts')));
    await tester.pumpAndSettle();
    final list = find.byKey(const Key('shortcut-editor-list-panel'));
    final width = tester.getSize(list).width;
    await tester.enterText(
      find.byKey(const Key('shortcut-editor-filter')),
      'no-match-acceptance',
    );
    await tester.pumpAndSettle();
    expect(find.text('No matching actions'), findsOneWidget);
    expect(tester.getSize(list).width, width);
    expect(tester.takeException(), isNull);
  });

  testWidgets('change status clears when a selection is reverted', (
    tester,
  ) async {
    await _pumpDefaultsDialog(tester, surfaceSize: const Size(1200, 900));
    expect(find.text('No changes'), findsNothing);
    await tester.tap(find.byKey(const Key('defaults-language-options')));
    await tester.pumpAndSettle();
    await tester.tap(
      find.byKey(const Key('default-language-option-english')).last,
    );
    await tester.pumpAndSettle();
    expect(find.text('Unsaved changes'), findsOneWidget);
    await tester.tap(find.byKey(const Key('defaults-section-appearance')));
    await tester.pumpAndSettle();
    expect(find.text('Unsaved changes'), findsOneWidget);
    await tester.tap(find.byKey(const Key('defaults-section-general')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('defaults-language-options')));
    await tester.pumpAndSettle();
    await tester.tap(
      find.byKey(const Key('default-language-option-system')).last,
    );
    await tester.pumpAndSettle();
    expect(find.text('No changes'), findsNothing);
    expect(
      tester
          .widget<FilledButton>(find.byKey(const Key('defaults-save')))
          .onPressed,
      isNull,
    );
  });

  testWidgets('reset menu stages a profile reset and cancel discards it', (
    tester,
  ) async {
    final profile = defaultTerminalProfile();
    DefaultsAndAppearanceSelection? selection;
    await _pumpDefaultsDialogLauncher(
      tester,
      profiles: [profile],
      configuredDefaultProfileId: profile.id,
      effectiveDefaultProfileId: profile.id,
      onSelection: (value) => selection = value,
    );
    await tester.tap(find.byKey(const Key('defaults-reset-menu')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Reset default'));
    await tester.pumpAndSettle();
    expect(find.text('Unsaved changes'), findsOneWidget);
    await tester.tap(find.byKey(const Key('defaults-cancel')));
    await tester.pumpAndSettle();
    expect(selection, isNull);
    await tester.tap(find.byKey(const Key('open-defaults-profile-test')));
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<AppDropdownFormField<String>>(
            find.byKey(const Key('defaults-profile-select')),
          )
          .initialValue,
      profile.id,
    );
    expect(find.text('No changes'), findsNothing);
  });

  for (final brightness in Brightness.values) {
    testWidgets(
      'all desktop sections reflow at 680 px and 2x text in $brightness',
      (tester) async {
        await _pumpDefaultsDialog(
          tester,
          surfaceSize: const Size(680, 620),
          textScale: 2,
          brightness: brightness,
        );
        for (final section in [
          'appearance',
          'shortcuts',
          'security',
          'data',
          'general',
        ]) {
          final navigation = find.byKey(Key('defaults-section-$section'));
          await tester.ensureVisible(navigation);
          await tester.tap(navigation);
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull, reason: section);
          if (section != 'shortcuts') {
            await tester.drag(
              find.byKey(const Key('defaults-appearance-scroll')),
              const Offset(0, -1500),
            );
            await tester.pumpAndSettle();
            expect(tester.takeException(), isNull, reason: '$section bottom');
          }
          expect(
            find.byKey(const Key('defaults-save')).hitTestable(),
            findsOneWidget,
          );
        }
      },
    );
  }

  for (final size in [
    const Size(375, 667),
    const Size(402, 874),
    const Size(874, 402),
  ]) {
    for (final scale in [1.0, 2.0, 3.0]) {
      testWidgets(
        'iPhone settings sections remain reachable at $size and ${scale}x',
        (tester) async {
          await _pumpDefaultsDialog(
            tester,
            surfaceSize: size,
            textScale: scale,
            platform: TargetPlatform.iOS,
            brightness: scale == 2 ? Brightness.dark : Brightness.light,
          );
          expect(
            find.byKey(const Key('defaults-mobile-sections')),
            findsOneWidget,
          );
          for (final section in [
            'general',
            'appearance',
            'security',
            'data',
            'shortcuts',
          ]) {
            final item = find.byKey(Key('defaults-section-$section'));
            final menuScroll = find.descendant(
              of: find.byKey(const Key('defaults-mobile-sections')),
              matching: find.byType(Scrollable),
            );
            await tester.scrollUntilVisible(item, 100, scrollable: menuScroll);
            await tester.pumpAndSettle();
            final viewport = tester.getRect(
              find.byKey(const Key('defaults-mobile-sections')),
            );
            final visibleItem = tester.getRect(item).intersect(viewport);
            expect(visibleItem.height, greaterThan(0));
            await tester.tapAt(visibleItem.center);
            await tester.pumpAndSettle();
            expect(
              find.byKey(const Key('defaults-mobile-sections')),
              findsNothing,
            );
            expect(
              tester.takeException(),
              isNull,
              reason: '$section at $size and $scale',
            );
            if (section != 'shortcuts') {
              final scroll = find.byKey(
                const Key('defaults-appearance-scroll'),
              );
              await tester.drag(scroll, const Offset(0, -1800));
              await tester.pumpAndSettle();
              expect(
                tester.takeException(),
                isNull,
                reason: 'scrolled $section',
              );
            }
            await tester.tap(
              find.byKey(
                Key(
                  section == 'shortcuts'
                      ? 'defaults-shortcuts-back'
                      : 'defaults-mobile-back',
                ),
              ),
            );
            await tester.pumpAndSettle();
            expect(
              find.byKey(const Key('defaults-mobile-sections')),
              findsOneWidget,
            );
          }
        },
      );
    }
  }

  testWidgets('wide defaults dialog navigates to compact permission controls', (
    tester,
  ) async {
    await _pumpDefaultsDialog(tester, surfaceSize: const Size(1200, 900));

    for (final key in <Key>[
      const Key('defaults-section-general'),
      const Key('defaults-section-appearance'),
      const Key('defaults-section-shortcuts'),
      const Key('defaults-section-security'),
      const Key('defaults-section-data'),
    ]) {
      expect(find.byKey(key), findsOneWidget);
    }
    expect(
      find.byKey(const Key('defaults-current-profile-summary')),
      findsNothing,
    );
    expect(
      find.byKey(const Key('defaults-terminal-permissions-panel')),
      findsNothing,
    );
    expect(find.byKey(const Key('shortcut-editor-list')), findsNothing);
    expect(find.byKey(const Key('defaults-language-options')), findsOneWidget);

    await tester.tap(find.byKey(const Key('defaults-language-options')));
    await tester.pumpAndSettle();
    await tester.tap(
      find.byKey(const Key('default-language-option-english')).last,
    );
    await tester.pumpAndSettle();
    await tester.pump();
    expect(
      tester
          .widget<FilledButton>(find.byKey(const Key('defaults-save')))
          .onPressed,
      isNotNull,
    );

    await tester.tap(find.byKey(const Key('defaults-section-security')));
    await tester.pumpAndSettle();

    expect(find.text('Security & permissions'), findsNWidgets(2));
    expect(
      find.byKey(const Key('defaults-terminal-permissions-panel')),
      findsOneWidget,
    );
    expect(
      find.byKey(const Key('defaults-current-profile-summary')),
      findsNothing,
    );
    expect(
      find.byKey(const Key('defaults-terminal-preset-filter')),
      findsNothing,
    );
    expect(find.byKey(const Key('defaults-language-options')), findsNothing);
    expect(
      find.byKey(const Key('defaults-osc52-policy-dropdown')),
      findsOneWidget,
    );
    expect(
      find.byKey(const Key('defaults-open-url-policy-dropdown')),
      findsOneWidget,
    );
    expect(
      find.byKey(const Key('defaults-request-attention-policy-dropdown')),
      findsOneWidget,
    );
    expect(
      find.text(
        'Require confirmation for each accepted request from the active terminal.',
      ),
      findsOneWidget,
    );

    await tester.tap(find.byKey(const Key('defaults-osc52-policy-dropdown')));
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();

    expect(
      find.text(
        'Allow trusted terminal sessions to use OSC 52 without prompting.',
      ),
      findsOneWidget,
    );
    expect(
      tester
          .widget<FilledButton>(find.byKey(const Key('defaults-save')))
          .onPressed,
      isNotNull,
    );

    await tester.ensureVisible(
      find.byKey(const Key('defaults-manage-report-variables')),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('defaults-manage-report-variables')));
    await tester.pumpAndSettle();
    expect(
      find.byKey(const Key('defaults-report-variable-management')),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('wide defaults dialog renders shortcuts as a persistent tab', (
    tester,
  ) async {
    await _pumpDefaultsDialog(tester, surfaceSize: const Size(800, 700));

    await tester.tap(find.byKey(const Key('defaults-section-shortcuts')));
    await tester.pumpAndSettle();

    expect(
      find.byKey(const Key('defaults-shortcuts-tab-panel')),
      findsOneWidget,
    );
    expect(find.byKey(const Key('shortcut-editor-filter')), findsOneWidget);
    expect(find.byKey(const Key('shortcut-editor-list')), findsOneWidget);
    expect(find.byKey(const Key('defaults-shortcuts-entry')), findsNothing);
    expect(find.byKey(const Key('defaults-shortcuts-back')), findsNothing);
    expect(find.byKey(const Key('defaults-shortcuts-done')), findsNothing);
    expect(find.byKey(const Key('defaults-save')), findsOneWidget);
    expect(
      find.byKey(const Key('defaults-terminal-permissions-panel')),
      findsNothing,
    );

    await tester.tap(find.byKey(const Key('defaults-section-appearance')));
    await tester.pumpAndSettle();

    expect(
      find.byKey(const Key('defaults-terminal-preset-filter')),
      findsOneWidget,
    );
    expect(
      find.byKey(const Key('defaults-canvas-inset-panel')),
      findsOneWidget,
    );
    expect(find.byKey(const Key('shortcut-editor-list')), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('language selection is returned when defaults are saved', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1200, 900);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    DefaultsAndAppearanceSelection? selection;

    await tester.pumpWidget(
      MaterialApp(
        theme: buildIanvsTerminalTheme(
          Brightness.light,
          platform: TargetPlatform.macOS,
        ),
        home: Builder(
          builder: (context) => TextButton(
            key: const Key('open-defaults'),
            onPressed: () async {
              selection = await showDialog<DefaultsAndAppearanceSelection>(
                context: context,
                builder: (_) => const DefaultsAndAppearanceDialog(
                  profiles: [],
                  configuredDefaultProfileId: null,
                  effectiveDefaultProfileId: null,
                  themeMode: TerminalThemeMode.system,
                  terminalViewportPadding:
                      TerminalAppAppearance.defaultTerminalViewportPadding,
                  restoreLayout: false,
                  osc52Policy: LocalTerminalOsc52Policy.profile,
                  openUrlPolicy: LocalTerminalOpenUrlPolicy.ask,
                  requestAttentionPolicy:
                      LocalTerminalRequestAttentionPolicy.disabled,
                  reportVariableDecisions: {},
                ),
              );
            },
            child: const Text('Open'),
          ),
        ),
      ),
    );

    await tester.tap(find.byKey(const Key('open-defaults')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('defaults-language-options')));
    await tester.pumpAndSettle();
    await tester.tap(
      find.byKey(const Key('default-language-option-english')).last,
    );
    await tester.pumpAndSettle();
    await tester.pump();
    await tester.tap(find.byKey(const Key('defaults-save')));
    await tester.pumpAndSettle();

    expect(selection?.languageMode, TerminalLanguageMode.english);
  });

  testWidgets('stale configured profile saves automatic fallback', (
    tester,
  ) async {
    final profile = defaultTerminalProfile();
    DefaultsAndAppearanceSelection? selection;
    await _pumpDefaultsDialogLauncher(
      tester,
      profiles: [profile],
      configuredDefaultProfileId: 'deleted-profile',
      effectiveDefaultProfileId: profile.id,
      onSelection: (value) => selection = value,
    );

    expect(
      tester
          .widget<AppDropdownFormField<String>>(
            find.byKey(const Key('defaults-profile-select')),
          )
          .initialValue,
      isNull,
    );
    expect(
      find.byTooltip(
        'New tabs use ${profile.name} automatically until you choose a fixed default.',
      ),
      findsOneWidget,
    );
    expect(
      tester
          .widget<FilledButton>(find.byKey(const Key('defaults-save')))
          .onPressed,
      isNotNull,
    );
    await tester.tap(find.byKey(const Key('defaults-save')));
    await tester.pumpAndSettle();

    expect(selection?.configuredDefaultProfileId, isNull);
  });

  testWidgets('fixed profile can be changed back to automatic fallback', (
    tester,
  ) async {
    final profile = defaultTerminalProfile();
    DefaultsAndAppearanceSelection? selection;
    await _pumpDefaultsDialogLauncher(
      tester,
      profiles: [profile],
      configuredDefaultProfileId: profile.id,
      effectiveDefaultProfileId: profile.id,
      onSelection: (value) => selection = value,
    );

    await tester.tap(find.byKey(const Key('defaults-profile-select')));
    await tester.pumpAndSettle();
    await tester.tap(
      find.byKey(const Key('default-profile-option-fallback')).last,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('defaults-save')));
    await tester.pumpAndSettle();

    expect(selection?.configuredDefaultProfileId, isNull);
  });

  testWidgets('long SSH option fits compact enlarged text', (tester) async {
    final profile = TerminalProfile(
      id: 'long-ssh',
      name:
          'Production bastion with a deliberately long descriptive profile name',
      shell: '/bin/zsh',
      connection: const terminal.TerminalConnectionConfig.ssh(
        host: 'an-extremely-long-bastion-hostname-for-production.example.test',
        user: 'deployment-operator-with-a-long-name',
        port: 2222,
      ),
    );
    await _pumpDefaultsDialog(
      tester,
      surfaceSize: const Size(390, 844),
      textScale: 1.5,
      profiles: [profile],
      effectiveDefaultProfileId: profile.id,
    );

    await tester.tap(find.byKey(const Key('defaults-profile-select')));
    await tester.pumpAndSettle();
    final option = find.byKey(const Key('default-profile-option-long-ssh'));
    expect(option, findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.tap(option.last);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  for (final brightness in Brightness.values) {
    testWidgets('small Mac settings stays navigable in $brightness', (
      tester,
    ) async {
      await _pumpDefaultsDialog(
        tester,
        surfaceSize: const Size(680, 520),
        brightness: brightness,
        textScale: 1.5,
      );
      final general = find.byKey(const Key('defaults-section-general'));
      expect(general, findsOneWidget);
      await tester.tap(general);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pumpAndSettle();
      expect(
        find.byKey(const Key('defaults-terminal-preset-filter')),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(
        find.byKey(const Key('defaults-terminal-preset-filter')),
        findsOneWidget,
      );
      await tester.ensureVisible(
        find.byKey(const Key('defaults-section-data')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('defaults-section-data')));
      await tester.pumpAndSettle();
    });
  }

  for (final save in [false, true]) {
    testWidgets('permission detail stages until parent save=$save', (
      tester,
    ) async {
      DefaultsAndAppearanceSelection? result;
      final profile = defaultTerminalProfile();
      await _pumpDefaultsDialogLauncher(
        tester,
        profiles: [profile],
        configuredDefaultProfileId: profile.id,
        effectiveDefaultProfileId: profile.id,
        platform: TargetPlatform.iOS,
        onSelection: (value) => result = value,
      );
      final security = find.byKey(const Key('defaults-section-security'));
      await tester.ensureVisible(security);
      await tester.tap(security);
      await tester.pumpAndSettle();
      final summary = find.byKey(const Key('defaults-osc52-options-summary'));
      await tester.tap(summary);
      await tester.pumpAndSettle();
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<FilledButton>(find.byKey(const Key('defaults-save')))
            .onPressed,
        isNull,
      );
      await tester.tap(summary);
      await tester.pumpAndSettle();
      final policy = find.byKey(const Key('default-osc52-policy-disabled'));
      await tester.ensureVisible(policy);
      await tester.tap(policy);
      await tester.pumpAndSettle();
      expect(result, isNull);
      if (save) {
        await tester.tap(find.byKey(const Key('defaults-save')));
      } else {
        await tester.tap(find.byKey(const Key('defaults-mobile-back')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('defaults-mobile-back')));
      }
      await tester.pumpAndSettle();
      expect(
        result?.osc52Policy,
        save ? LocalTerminalOsc52Policy.disabled : null,
      );
    });
  }

  testWidgets('compact defaults dialog keeps the touch-friendly radio layout', (
    tester,
  ) async {
    await _pumpDefaultsDialog(tester, surfaceSize: const Size(390, 844));

    expect(find.byKey(const Key('defaults-section-general')), findsNothing);
    final summary = find.byKey(const Key('defaults-osc52-options-summary'));
    await tester.ensureVisible(summary);
    await tester.tap(summary);
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('defaults-osc52-options')), findsOneWidget);
    expect(
      find.byKey(const Key('default-osc52-policy-profile')),
      findsOneWidget,
    );
    expect(
      find.byKey(const Key('defaults-terminal-permissions-panel')),
      findsNothing,
    );
    expect(tester.takeException(), isNull);
  });
}

Future<void> _pumpDefaultsDialog(
  WidgetTester tester, {
  required Size surfaceSize,
  Brightness brightness = Brightness.light,
  double textScale = 1,
  TargetPlatform platform = TargetPlatform.macOS,
  List<TerminalProfile> profiles = const [],
  String? configuredDefaultProfileId,
  String? effectiveDefaultProfileId,
  PortableMasterKeyRepository? masterKeyRepository,
  bool openDataServiceInitially = false,
  DataApiConfiguration dataApiConfiguration =
      const DataApiConfiguration.disabled(),
  DataApiAccountManager? accountManager,
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = surfaceSize;
  addTearDown(tester.view.resetDevicePixelRatio);
  addTearDown(tester.view.resetPhysicalSize);
  await tester.pumpWidget(
    MaterialApp(
      theme: buildIanvsTerminalTheme(brightness, platform: platform),
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(
          context,
        ).copyWith(textScaler: TextScaler.linear(textScale)),
        child: child!,
      ),
      home: Scaffold(
        body: DefaultsAndAppearanceDialog(
          accountManager: accountManager,
          masterKeyRepository: masterKeyRepository,
          openDataServiceInitially: openDataServiceInitially,
          dataApiConfiguration: dataApiConfiguration,
          profiles: profiles,
          configuredDefaultProfileId: configuredDefaultProfileId,
          effectiveDefaultProfileId: effectiveDefaultProfileId,
          themeMode: TerminalThemeMode.system,
          terminalViewportPadding:
              TerminalAppAppearance.defaultTerminalViewportPadding,
          restoreLayout: false,
          osc52Policy: LocalTerminalOsc52Policy.profile,
          openUrlPolicy: LocalTerminalOpenUrlPolicy.ask,
          requestAttentionPolicy: LocalTerminalRequestAttentionPolicy.disabled,
          reportVariableDecisions: const {},
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _pumpDefaultsDialogLauncher(
  WidgetTester tester, {
  required List<TerminalProfile> profiles,
  required String? configuredDefaultProfileId,
  required String? effectiveDefaultProfileId,
  required ValueChanged<DefaultsAndAppearanceSelection?> onSelection,
  TerminalViewMode? preferredTerminalMode,
  AiSettingsController? aiSettings,
  TargetPlatform platform = TargetPlatform.macOS,
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = platform == TargetPlatform.iOS
      ? const Size(390, 844)
      : const Size(1200, 900);
  addTearDown(tester.view.resetDevicePixelRatio);
  addTearDown(tester.view.resetPhysicalSize);
  await tester.pumpWidget(
    MaterialApp(
      theme: buildIanvsTerminalTheme(Brightness.light, platform: platform),
      home: Builder(
        builder: (context) => Scaffold(
          body: TextButton(
            key: const Key('open-defaults-profile-test'),
            onPressed: () async {
              onSelection(
                await showDialog<DefaultsAndAppearanceSelection>(
                  context: context,
                  builder: (_) => DefaultsAndAppearanceDialog(
                    aiSettings: aiSettings,
                    preferredTerminalMode: preferredTerminalMode,
                    profiles: profiles,
                    configuredDefaultProfileId: configuredDefaultProfileId,
                    effectiveDefaultProfileId: effectiveDefaultProfileId,
                    themeMode: TerminalThemeMode.system,
                    terminalViewportPadding:
                        TerminalAppAppearance.defaultTerminalViewportPadding,
                    restoreLayout: false,
                    osc52Policy: LocalTerminalOsc52Policy.profile,
                    openUrlPolicy: LocalTerminalOpenUrlPolicy.ask,
                    requestAttentionPolicy:
                        LocalTerminalRequestAttentionPolicy.disabled,
                    reportVariableDecisions: const {},
                  ),
                ),
              );
            },
            child: const Text('Open'),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.byKey(const Key('open-defaults-profile-test')));
  await tester.pumpAndSettle();
}

class _AccountManager implements DataApiAccountManager {
  DataApiConfiguration configuration = DataApiConfiguration.remote(
    'https://example.test',
  );
  DataApiAccountInfo? account;
  DataApiRemoteLoginRequest? lastRequest;
  bool failSignOut = false;
  @override
  Future<DataApiConfiguration> load() async => configuration;
  @override
  Future<void> save(DataApiConfiguration value) async {
    configuration = value;
  }

  @override
  Future<DataApiAccountInfo?> loadAccountInfo() async => account;
  @override
  Future<void> connectAndSaveRemote(DataApiRemoteLoginRequest request) async {
    lastRequest = request;
    configuration = DataApiConfiguration.remote(request.baseUri.toString());
    account = DataApiAccountInfo(
      baseUri: request.baseUri,
      username: 'historical',
      expiresAt: DateTime.utc(2030),
    );
  }

  @override
  Future<void> signOut() async {
    if (failSignOut) throw StateError('Sign out failed');
    account = null;
    configuration = const DataApiConfiguration.disabled();
  }
}
