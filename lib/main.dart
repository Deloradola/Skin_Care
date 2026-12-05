import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';

import 'package:skin_care/backend/repositories/auth_repository.dart';
import 'package:skin_care/backend/repositories/firebase_auth_repository.dart';
import 'package:skin_care/backend/repositories/firestore_product_repository.dart';
import 'package:skin_care/backend/repositories/profile_repository.dart';
import 'package:skin_care/backend/screens/login_backend.dart';
import 'package:skin_care/backend/screens/product_home_screen.dart';
import 'package:skin_care/backend/screens/sign_up_backend.dart';
import 'package:skin_care/backend/screens/app_shell.dart';
import 'package:skin_care/backend/screens/sign_up.dart';

const FirebaseOptions _webFirebaseOptions = FirebaseOptions(
  apiKey: 'AIzaSyDSC1lpGdhJqfnBnQjTXKqHq0zLl60faPg',
  authDomain: 'daily-skin-care-91d46.firebaseapp.com',
  projectId: 'daily-skin-care-91d46',
  storageBucket: 'daily-skin-care-91d46.firebasestorage.app',
  messagingSenderId: '385740147508',
  appId: '1:385740147508:web:9f97124d1f525b8b0df361',
  measurementId: 'G-TSJ6WHF45V',
);

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Web uses the options above. Android/iOS read their native config files
  // (google-services.json / GoogleService-Info.plist), so no options are passed.
  await Firebase.initializeApp(
    options: kIsWeb ? _webFirebaseOptions : null,
  );

  final authRepository = FirebaseAuthRepository();
  runApp(
    DailySkinCareApp(
      authRepository: authRepository,
      loginBackend: LoginBackend(authRepository),
      signUpBackend: SignUpBackend(authRepository),
      // Seeded with the signed-in user's profile once they sign in.
      profileRepositoryFactory: InMemoryProfileRepository.new,
    ),
  );
}

class DailySkinCareApp extends StatelessWidget {
  const DailySkinCareApp({
    super.key,
    required this.authRepository,
    required this.loginBackend,
    required this.signUpBackend,
    required this.profileRepositoryFactory,
  });

  final FirebaseAuthRepository authRepository;
  final LoginBackend loginBackend;
  final SignUpBackend signUpBackend;
  final ProfileRepositoryFactory profileRepositoryFactory;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Daily Skin Care',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color.fromARGB(255, 71, 196, 194),
          surface: const Color(0xFFF3F7F6),
        ),
        inputDecorationTheme: const InputDecorationTheme(
          border: OutlineInputBorder(),
        ),
      ),
      home: AuthGate(
        authRepository: authRepository,
        loginBackend: loginBackend,
        signUpBackend: signUpBackend,
        profileRepositoryFactory: profileRepositoryFactory,
      ),
    );
  }
}

/// Shows the login screen when signed out and the home screen when signed in.
/// It listens to FirebaseAuth directly because AuthRepository has no
/// auth-state stream.
class AuthGate extends StatelessWidget {
  const AuthGate({
    super.key,
    required this.authRepository,
    required this.loginBackend,
    required this.signUpBackend,
    required this.profileRepositoryFactory,
  });

  final FirebaseAuthRepository authRepository;
  final LoginBackend loginBackend;
  final SignUpBackend signUpBackend;
  final ProfileRepositoryFactory profileRepositoryFactory;

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<User?>(
      stream: FirebaseAuth.instance.authStateChanges(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }
        final user = snapshot.data;
        if (user == null) {
          return LoginScreen(
            loginBackend: loginBackend,
            signUpBackend: signUpBackend,
          );
        }
        return AppShell(
          key: ValueKey(user.uid),
          user: user,
          authRepository: authRepository,
          productRepository: FirestoreProductRepository(),
          profileRepositoryFactory: profileRepositoryFactory,
        );
      },
    );
  }
}

class LoginScreen extends StatefulWidget {
  const LoginScreen({
    super.key,
    required this.loginBackend,
    required this.signUpBackend,
  });

  final LoginBackend loginBackend;
  final SignUpBackend signUpBackend;

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _loading = false;
  bool _obscurePassword = true;
  String? _error;

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  /// Runs a backend call and turns any failure into a message for the screen.
  Future<void> _run(Future<void> Function() action, {String? success}) async {
    setState(() {
      _loading = true;
      _error = null;
    });

    String? error;
    try {
      await action();
    } on FormatException catch (e) {
      error = e.message; // validation errors from LoginBackend
    } on AuthenticationException catch (e) {
      error = e.message; // Firebase errors from the repository
    } catch (_) {
      error = 'Something went wrong. Please try again.';
    }

    if (!mounted) return; // on a successful sign-in the AuthGate swaps screens
    setState(() {
      _loading = false;
      _error = error;
    });
    if (error == null && success != null) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(success)));
    }
  }

  Future<void> _signIn() => _run(
        () => widget.loginBackend.login(
          email: _emailController.text,
          password: _passwordController.text,
        ),
      );

  void _openSignUp() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => SignUpScreen(backend: widget.signUpBackend),
      ),
    );
  }

  Future<void> _resetPassword() => _run(
        () => widget.loginBackend.requestPasswordReset(_emailController.text),
        success: 'If an account exists for that email, a reset link is on its way.',
      );

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 400),
              child: AutofillGroup(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      'Daily Skin Care',
                      style: theme.textTheme.headlineMedium
                          ?.copyWith(fontWeight: FontWeight.w600),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Sign in to pick up today\'s routine.',
                      style: theme.textTheme.bodyLarge,
                    ),
                    const SizedBox(height: 32),
                    TextField(
                      controller: _emailController,
                      enabled: !_loading,
                      keyboardType: TextInputType.emailAddress,
                      textInputAction: TextInputAction.next,
                      autofillHints: const [AutofillHints.email],
                      decoration: const InputDecoration(labelText: 'Email'),
                    ),
                    const SizedBox(height: 16),
                    TextField(
                      controller: _passwordController,
                      enabled: !_loading,
                      obscureText: _obscurePassword,
                      textInputAction: TextInputAction.done,
                      autofillHints: const [AutofillHints.password],
                      onSubmitted: (_) => _loading ? null : _signIn(),
                      decoration: InputDecoration(
                        labelText: 'Password',
                        suffixIcon: IconButton(
                          tooltip: _obscurePassword
                              ? 'Show password'
                              : 'Hide password',
                          icon: Icon(
                            _obscurePassword
                                ? Icons.visibility_outlined
                                : Icons.visibility_off_outlined,
                          ),
                          onPressed: () => setState(
                            () => _obscurePassword = !_obscurePassword,
                          ),
                        ),
                      ),
                    ),
                    if (_error != null) ...[
                      const SizedBox(height: 16),
                      Text(
                        _error!,
                        style: TextStyle(color: theme.colorScheme.error),
                      ),
                    ],
                    const SizedBox(height: 24),
                    FilledButton(
                      onPressed: _loading ? null : _signIn,
                      child: _loading
                          ? const SizedBox(
                              height: 20,
                              width: 20,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Text('Sign in'),
                    ),
                    const SizedBox(height: 8),
                    TextButton(
                      onPressed: _loading ? null : _resetPassword,
                      child: const Text('Email me a reset link'),
                    ),
                    TextButton(
                      onPressed: _loading ? null : _openSignUp,
                      child: const Text('Create an account'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}