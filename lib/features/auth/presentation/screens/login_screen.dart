import 'package:flutter/material.dart';

import 'package:movie/core/constants/app_assets.dart';
import 'package:movie/core/constants/app_colors.dart';
import 'package:movie/core/constants/app_dimens.dart';
import 'package:movie/core/routing/app_routes.dart';
import 'package:movie/core/utils/ui_helpers.dart';
import 'package:movie/core/utils/validators.dart';
import 'package:movie/core/widgets/app_button.dart';
import 'package:movie/core/widgets/app_logo.dart';
import 'package:movie/core/widgets/app_text_field.dart';
import 'package:movie/features/auth/presentation/widgets/language_switch.dart';
import 'package:movie/features/auth/presentation/widgets/or_divider.dart';
import 'package:movie/features/auth/presentation/widgets/auth_link_text.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _isEnglish = true;

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  void _login() {
    // validate() runs every field's validator and shows the error messages.
    if (!(_formKey.currentState?.validate() ?? false)) return;

    // UI phase: there is NO real authentication yet. A valid-looking form
    // simply opens the app. Firebase/API auth will replace this later.
    Navigator.pushReplacementNamed(context, AppRoutes.mainLayout);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        // Scroll view = the keyboard never causes an overflow.
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(AppDimens.screenPadding),
          child: Form(
            key: _formKey,
            child: Column(
              children: [
                const SizedBox(height: 40),
                const AppLogo(size: 118),
                const SizedBox(height: 60),
                AppTextField(
                  hint: 'Email',
                  prefixIcon: Icons.email,
                  controller: _emailController,
                  keyboardType: TextInputType.emailAddress,
                  validator: Validators.email,
                ),
                const SizedBox(height: 22),
                AppTextField(
                  hint: 'Password',
                  prefixIcon: Icons.lock,
                  isPassword: true,
                  controller: _passwordController,
                  textInputAction: TextInputAction.done,
                  validator: Validators.password,
                  onSubmitted: (_) => _login(),
                ),
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton(
                    onPressed: () =>
                        Navigator.pushNamed(context, AppRoutes.forgetPassword),
                    child: const Text(
                      'Forget Password ?',
                      style: TextStyle(color: AppColors.primary, fontSize: 14),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                AppButton(text: 'Login', onPressed: _login),
                const SizedBox(height: 22),
                AuthLinkText(
                  text: "Don't Have Account ? ",
                  linkText: 'Create One',
                  onTap: () => Navigator.pushNamed(context, AppRoutes.register),
                ),
                const SizedBox(height: 28),
                const OrDivider(),
                const SizedBox(height: 28),
                AppButton(
                  text: 'Login With Google',
                  icon: Image.asset(
                    AppAssets.googleLogo,
                    width: 26,
                    height: 26,
                  ),
                  onPressed: () => showAppMessage(
                    context,
                    'Google sign-in will be available once authentication is connected.',
                  ),
                ),
                const SizedBox(height: 32),
                LanguageSwitch(
                  isEnglish: _isEnglish,
                  onChanged: (value) => setState(() => _isEnglish = value),
                ),
                const SizedBox(height: 16),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
