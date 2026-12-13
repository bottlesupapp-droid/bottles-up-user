import 'package:bottles_up_user/core/theme/app_tokens.dart';
import 'package:bottles_up_user/core/ui/bu_kit.dart';
import 'package:bottles_up_user/features/auth/models/auth_state.dart';
import 'package:bottles_up_user/features/auth/providers/auth_provider.dart';
import 'package:bottles_up_user/features/auth/screens/login_screen.dart';
import 'package:bottles_up_user/features/auth/screens/phone_login_screen.dart';
import 'package:bottles_up_user/features/auth/screens/signup_screen.dart';
import 'package:bottles_up_user/features/splash/screens/splash_screen.dart';
import 'package:bottles_up_user/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

// The first-run screens (splash, sign in, sign up, phone sign in) in the prototype's look: the official wordmark in place of the old Syne-font text,
// the design's colours for messages and the spinner, and the canvas with its soft orange glows (the splash is the app icon's picture on black). Behaviour is not touched.
const t = BuTokens.dark;

class _FakeAuth extends Auth {
  @override
  Future<bool> build() async => false;
}

class _FakeStateNotifier extends StateNotifier<AuthState> implements AuthNotifier {
  _FakeStateNotifier() : super(const AuthState.initial());

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Future<void> open(WidgetTester tester, Widget screen, {bool settle = true}) async {
  tester.view.physicalSize = const Size(800, 1600);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(ProviderScope(
    overrides: [authProvider.overrideWith(_FakeAuth.new), authStateProvider.overrideWith((ref) => _FakeStateNotifier())],
    child: MaterialApp(theme: AppTheme.darkTheme, home: screen),
  ));
  // (The auth state is read asynchronously: until it has, the buttons are disabled and drawn as such.)
  settle ? await tester.pumpAndSettle() : await tester.pump();
}

void main() {
  group('sign in', () {
    testWidgets('shows the official wordmark, not text in a downloaded font', (tester) async {
      await open(tester, const LoginScreen());
      expect(find.byType(BuWordmark), findsOneWidget);
      expect(find.text('BottlesUp'), findsNothing, reason: 'the name is the picture now');
    });

    testWidgets('"Welcome Back" is muted, and Login is the orange button with near-black text', (tester) async {
      await open(tester, const LoginScreen());
      expect(tester.widget<Text>(find.text('Welcome Back')).style!.color, t.muted);
      final login = find.widgetWithText(ElevatedButton, 'Login');
      final material = tester.widget<Material>(find.descendant(of: login, matching: find.byType(Material)).first);
      expect(material.color, t.orange);
      final label = tester.widget<RichText>(find.descendant(of: login, matching: find.byType(RichText)).first);
      expect(label.text.style!.color, t.onOrange);
    });

    testWidgets('the message about the terms is the design\'s red', (tester) async {
      await open(tester, const LoginScreen());
      await tester.enterText(find.byType(TextFormField).at(0), 'sam@example.com');
      await tester.enterText(find.byType(TextFormField).at(1), 'secret-pass');
      await tester.tap(find.widgetWithText(ElevatedButton, 'Login'));
      await tester.pump();
      expect(find.text('Please accept the terms and conditions'), findsOneWidget);
      expect(tester.widget<SnackBar>(find.byType(SnackBar)).backgroundColor, t.red);
    });

  });

  group('sign up', () {
    testWidgets('shows the wordmark and the muted heading', (tester) async {
      await open(tester, const SignupScreen());
      expect(find.byType(BuWordmark), findsOneWidget);
      // ("Create Account" is also the button's label: the heading is the first.)
      expect(tester.widget<Text>(find.text('Create Account').first).style!.color, t.muted);
    });
  });

  group('phone sign in', () {
    testWidgets('its title is the theme\'s heading, not text in a downloaded font', (tester) async {
      await open(tester, const PhoneLoginScreen());
      final title = tester.widget<Text>(find.text('Phone Login'));
      expect(title.style!.fontSize, 29);
      expect(title.style!.fontWeight, FontWeight.w800);
      expect(title.style!.fontFamily, 'Inter');
    });
  });

  group('splash', () {
    /// The splash waits [splashDuration] before it looks at the sign-in state; take it off the screen first so the wait ends quietly.
    Future<void> leave(WidgetTester tester) async {
      await tester.pumpWidget(const SizedBox());
      await tester.pump(splashDuration + const Duration(seconds: 1));
    }

    testWidgets('the app icon\'s picture over the whole screen, on black, and nothing else: no words, no loading mark', (tester) async {
      await open(tester, const SplashScreen(), settle: false);
      final image = tester.widget<Image>(find.byKey(const Key('splash-image')));
      expect((image.image as AssetImage).assetName, splashImageAsset);
      expect(splashImageAsset, 'assets/brand/app_icon.png');
      expect(tester.widget<Scaffold>(find.byType(Scaffold)).backgroundColor, splashBackground);
      expect(splashBackground, const Color(0xFF000000));
      // The picture's box is the whole screen (800 x 1600 here); the square picture inside it is scaled up to the short side and centred, never cut off.
      expect(tester.getTopLeft(find.byKey(const Key('splash-image'))), Offset.zero);
      expect(tester.getSize(find.byKey(const Key('splash-image'))), const Size(800, 1600));
      expect(image.fit, BoxFit.contain);
      expect(find.byType(Text), findsNothing);
      expect(find.byType(CircularProgressIndicator), findsNothing);
      expect(find.byKey(const Key('splash-still-mark')), findsNothing);
      await leave(tester);
    });

    testWidgets('on a phone the picture box is the whole screen, and a screen reader says the name', (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(ProviderScope(
        overrides: [authProvider.overrideWith(_FakeAuth.new), authStateProvider.overrideWith((ref) => _FakeStateNotifier())],
        child: MaterialApp(theme: AppTheme.lightTheme, home: const SplashScreen()),
      ));
      expect(tester.getSize(find.byKey(const Key('splash-image'))), const Size(390, 844));
      expect(tester.widget<Image>(find.byKey(const Key('splash-image'))).semanticLabel, 'BottlesUp');
      // Black on a phone set to light too: the native launch screen is the same black.
      expect(tester.widget<Scaffold>(find.byType(Scaffold)).backgroundColor, splashBackground);
      await leave(tester);
    });

    testWidgets('nothing on it moves', (tester) async {
      await open(tester, const SplashScreen(), settle: false);
      await tester.pump(const Duration(milliseconds: 100));
      expect(tester.binding.hasScheduledFrame, isFalse);
      await leave(tester);
    });

    testWidgets('it stays five seconds before it looks at the sign-in state, even when that turns up sooner', (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final auth = _FakeStateNotifier();
      var asked = 0;
      await tester.pumpWidget(ProviderScope(
        overrides: [authProvider.overrideWith(_FakeAuth.new), authStateProvider.overrideWith((ref) => auth)],
        child: MaterialApp(
          theme: AppTheme.darkTheme,
          // (The router needs Supabase, so the test answers "where is the app" itself; asking is what the splash does the moment its wait is over.)
          home: SplashScreen(currentPath: () {
            asked++;
            return '/elsewhere';
          }),
        ),
      ));
      expect(splashDuration, const Duration(seconds: 5));
      await tester.pump(const Duration(milliseconds: 500));
      // ignore: invalid_use_of_protected_member
      auth.state = const AuthState.unauthenticated();
      await tester.pump(const Duration(milliseconds: 4400));
      expect(asked, 0, reason: '4.9 seconds in, it is still showing the picture');
      await tester.pump(const Duration(milliseconds: 200));
      expect(asked, 1, reason: 'at 5.1 seconds it has looked');
      await leave(tester);
    });

    testWidgets('the status and navigation bars are hidden while it is up, and come back when it goes', (tester) async {
      final calls = <String>[];
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
        if (call.method == 'SystemChrome.setEnabledSystemUIMode' || call.method == 'SystemChrome.setEnabledSystemUIOverlays') {
          calls.add('${call.method} ${call.arguments}');
        }
        return null;
      });
      addTearDown(() => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, null));
      await open(tester, const SplashScreen(), settle: false);
      expect(calls, ['SystemChrome.setEnabledSystemUIMode SystemUiMode.immersiveSticky']);
      await leave(tester);
      expect(calls.last, 'SystemChrome.setEnabledSystemUIOverlays [SystemUiOverlay.top, SystemUiOverlay.bottom]');
    });
  });
}
