import 'package:bottles_up_user/core/theme/app_tokens.dart';
import 'package:bottles_up_user/core/ui/bottle_pop.dart';
import 'package:bottles_up_user/core/ui/bu_kit.dart';
import 'package:bottles_up_user/features/auth/models/auth_state.dart';
import 'package:bottles_up_user/features/auth/providers/auth_provider.dart';
import 'package:bottles_up_user/features/auth/screens/login_screen.dart';
import 'package:bottles_up_user/features/auth/screens/phone_login_screen.dart';
import 'package:bottles_up_user/features/auth/screens/signup_screen.dart';
import 'package:bottles_up_user/features/splash/screens/splash_screen.dart';
import 'package:bottles_up_user/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

// The first-run screens (splash, sign in, sign up, phone sign in) in the prototype's look: the official wordmark in place of the old Syne-font text,
// the design's colours for messages and the spinner, and the canvas with its soft orange glows. Behaviour is not touched.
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
    /// The splash waits three seconds before it looks at the sign-in state; take it off the screen first so the wait ends quietly.
    Future<void> leave(WidgetTester tester) async {
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 4));
    }

    testWidgets('the bottle over the wordmark and a loading mark on the backdrop; no words', (tester) async {
      await open(tester, const SplashScreen(), settle: false);
      expect(find.byType(BottlePop), findsOneWidget);
      // The name alone: the usual logo has its own small bottle, and one bottle is enough.
      expect(find.byType(BuWordmarkText), findsOneWidget);
      expect(find.byType(BuWordmark), findsNothing);
      expect(find.byType(BuBackdrop), findsOneWidget);
      expect(find.byType(Text), findsNothing);
      expect(tester.getBottomLeft(find.byType(BottlePop)).dy, lessThan(tester.getTopLeft(find.byType(BuWordmarkText)).dy));
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      expect(find.byKey(const Key('splash-still-mark')), findsNothing);
      await leave(tester);
    });

    testWidgets('with reduce motion on, nothing on it moves', (tester) async {
      tester.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(disableAnimations: true);
      addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
      await open(tester, const SplashScreen(), settle: false);
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.byKey(const Key('splash-still-mark')), findsOneWidget);
      expect(find.byType(CircularProgressIndicator), findsNothing);
      expect(tester.binding.hasScheduledFrame, isFalse);
      await leave(tester);
    });
  });
}
