import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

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
import 'package:movie/features/auth/presentation/cubit/login_cubit.dart';
import 'package:movie/features/profile/presentation/cubit/profile_cubit.dart';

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
    context.read<LoginCubit>().loginWithEmail(
      email: _emailController.text,
      password: _passwordController.text,
    );
  }

  void _onLoginState(BuildContext context, LoginState state) {
    switch (state) {
      case LoginSuccess(:final profile):
        context.read<ProfileCubit>().setProfile(profile);
        // Home becomes the only route: Back can't return to Login.
        Navigator.pushNamedAndRemoveUntil(
          context,
          AppRoutes.mainLayout,
          (_) => false,
        );
      case LoginFailure(:final message):
        showAppMessage(context, message);
      case LoginInitial() || LoginLoading():
        break;
    }
  }

  @override
  Widget build(BuildContext context) {
    return BlocListener<LoginCubit, LoginState>(
      listener: _onLoginState,
      child: Scaffold(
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
                      onPressed: () => Navigator.pushNamed(
                        context,
                        AppRoutes.forgetPassword,
                      ),
                      child: const Text(
                        'Forget Password ?',
                        style: TextStyle(
                          color: AppColors.primary,
                          fontSize: 14,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  BlocSelector<LoginCubit, LoginState, bool>(
                    selector: (state) =>
                        state is LoginLoading &&
                        state.method == LoginMethod.email,
                    builder: (context, isLoading) => AppButton(
                      text: 'Login',
                      onPressed: _login,
                      isLoading: isLoading,
                    ),
                  ),
                  const SizedBox(height: 22),
                  AuthLinkText(
                    text: "Don't Have Account ? ",
                    linkText: 'Create One',
                    onTap: () =>
                        Navigator.pushNamed(context, AppRoutes.register),
                  ),
                  const SizedBox(height: 28),
                  const OrDivider(),
                  const SizedBox(height: 28),
                  BlocSelector<LoginCubit, LoginState, bool>(
                    selector: (state) =>
                        state is LoginLoading &&
                        state.method == LoginMethod.google,
                    builder: (context, isLoading) => AppButton(
                      text: 'Login With Google',
                      icon: Image.asset(
                        AppAssets.googleLogo,
                        width: 26,
                        height: 26,
                      ),
                      onPressed: context.read<LoginCubit>().loginWithGoogle,
                      isLoading: isLoading,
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
      ),
    );
  }
}
