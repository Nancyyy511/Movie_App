import 'package:flutter/material.dart';

import 'package:movie/core/constants/app_dimens.dart';
import 'package:movie/core/routing/app_routes.dart';
import 'package:movie/core/utils/validators.dart';
import 'package:movie/features/profile/domain/entities/user_profile.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:movie/core/utils/ui_helpers.dart';
import 'package:movie/features/profile/presentation/cubit/profile_cubit.dart';
import 'package:movie/core/widgets/app_button.dart';
import 'package:movie/core/widgets/app_text_field.dart';
import 'package:movie/core/widgets/custom_app_bar.dart';
import 'package:movie/features/auth/presentation/widgets/language_switch.dart';
import 'package:movie/features/auth/presentation/widgets/auth_link_text.dart';
import 'package:movie/features/auth/presentation/widgets/avatar_carousel.dart';

class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _confirmPassword = TextEditingController();
  final _phone = TextEditingController();

  int _avatarIndex = 1; // Figma shows the 2nd avatar in the middle
  bool _isEnglish = true;

  @override
  void dispose() {
    for (final c in [_name, _email, _password, _confirmPassword, _phone]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _createAccount() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;

    // UI phase: we only save the profile (in memory) through ProfileCubit
    // so the Profile screen can show it. No account is created on a server
    // yet - that will be the auth feature's data/domain layers.
    final error = await context.read<ProfileCubit>().updateProfile(
      UserProfile(
        name: _name.text,
        email: _email.text,
        phone: _phone.text,
        avatarIndex: _avatarIndex,
      ),
    );
    if (!mounted) return;
    if (error != null) {
      showAppMessage(context, error);
      return;
    }
    // Remove Login/Register from the history so Back doesn't return there.
    Navigator.pushNamedAndRemoveUntil(
      context,
      AppRoutes.mainLayout,
      (_) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    const gap = SizedBox(height: AppDimens.fieldGap);

    return Scaffold(
      appBar: const CustomAppBar(title: 'Register'),
      body: SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Form(
            key: _formKey,
            child: Column(
              children: [
                AvatarCarousel(
                  initialIndex: _avatarIndex,
                  onChanged: (i) => setState(() => _avatarIndex = i),
                ),
                const SizedBox(height: 8),
                const Text('Avatar', style: TextStyle(fontSize: 16)),
                const SizedBox(height: 16),
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppDimens.screenPadding,
                  ),
                  child: Column(
                    children: [
                      AppTextField(
                        hint: 'Name',
                        prefixIcon: Icons.badge,
                        controller: _name,
                        validator: Validators.name,
                      ),
                      gap,
                      AppTextField(
                        hint: 'Email',
                        prefixIcon: Icons.email,
                        controller: _email,
                        keyboardType: TextInputType.emailAddress,
                        validator: Validators.email,
                      ),
                      gap,
                      AppTextField(
                        hint: 'Password',
                        prefixIcon: Icons.lock,
                        isPassword: true,
                        controller: _password,
                        validator: Validators.password,
                      ),
                      gap,
                      AppTextField(
                        hint: 'Confirm Password',
                        prefixIcon: Icons.lock,
                        isPassword: true,
                        controller: _confirmPassword,
                        validator: (v) =>
                            Validators.confirmPassword(v, _password.text),
                      ),
                      gap,
                      AppTextField(
                        hint: 'Phone Number',
                        prefixIcon: Icons.phone,
                        controller: _phone,
                        keyboardType: TextInputType.phone,
                        textInputAction: TextInputAction.done,
                        validator: Validators.phone,
                      ),
                      gap,
                      AppButton(
                        text: 'Create Account',
                        onPressed: _createAccount,
                      ),
                      const SizedBox(height: 18),
                      AuthLinkText(
                        text: 'Already Have Account ? ',
                        linkText: 'Login',
                        onTap: () => Navigator.maybePop(context),
                      ),
                      const SizedBox(height: 18),
                      LanguageSwitch(
                        isEnglish: _isEnglish,
                        onChanged: (v) => setState(() => _isEnglish = v),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
