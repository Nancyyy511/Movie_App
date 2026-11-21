import 'package:flutter/material.dart';

import 'package:movie/core/constants/app_assets.dart';
import 'package:movie/core/constants/app_colors.dart';
import 'package:movie/core/constants/app_dimens.dart';
import 'package:movie/core/routing/app_routes.dart';
import 'package:movie/core/utils/ui_helpers.dart';
import 'package:movie/core/utils/validators.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:movie/features/profile/domain/entities/user_profile.dart';
import 'package:movie/features/profile/presentation/cubit/library_cubit.dart';
import 'package:movie/features/profile/presentation/cubit/profile_cubit.dart';
import 'package:movie/features/profile/presentation/cubit/profile_state.dart';
import 'package:movie/core/widgets/error_view.dart';
import 'package:movie/core/widgets/app_button.dart';
import 'package:movie/core/widgets/app_text_field.dart';
import 'package:movie/core/widgets/avatar_circle.dart';
import 'package:movie/core/widgets/custom_app_bar.dart';
import 'package:movie/features/profile/presentation/widgets/avatar_picker_sheet.dart';

/// Waits until [ProfileCubit] has the profile, THEN builds the form with it
/// (so the fields are never filled with empty values on a slow load).
class UpdateProfileScreen extends StatelessWidget {
  const UpdateProfileScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<ProfileCubit, ProfileState>(
      // Build the form once; later profile updates must not reset what the
      // user is typing.
      buildWhen: (previous, current) => previous is! ProfileLoaded,
      builder: (context, state) => switch (state) {
        ProfileLoaded(:final profile) => _UpdateProfileForm(initial: profile),
        ProfileLoading() => const Scaffold(
          appBar: CustomAppBar(title: 'Pick Avatar'),
          body: Center(child: CircularProgressIndicator()),
        ),
        ProfileError(:final message) => Scaffold(
          appBar: const CustomAppBar(title: 'Pick Avatar'),
          body: ErrorView(
            message: message,
            onRetry: context.read<ProfileCubit>().load,
          ),
        ),
      },
    );
  }
}

class _UpdateProfileForm extends StatefulWidget {
  const _UpdateProfileForm({required this.initial});

  /// The profile being edited. The form edits a COPY; nothing changes
  /// until "Update Data" is pressed.
  final UserProfile initial;

  @override
  State<_UpdateProfileForm> createState() => _UpdateProfileFormState();
}

class _UpdateProfileFormState extends State<_UpdateProfileForm> {
  final _formKey = GlobalKey<FormState>();

  UserProfile get _initial => widget.initial;

  // Form fields start with the current profile values.
  late final _name = TextEditingController(text: _initial.name);
  late final _phone = TextEditingController(text: _initial.phone);
  late int _avatarIndex = _initial.avatarIndex;

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    super.dispose();
  }

  Future<void> _pickAvatar() async {
    final index = await showAvatarPickerSheet(
      context,
      selectedIndex: _avatarIndex,
    );
    if (index != null) setState(() => _avatarIndex = index);
  }

  Future<void> _updateData() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    final error = await context.read<ProfileCubit>().updateProfile(
      _initial.copyWith(
        name: _name.text,
        phone: _phone.text,
        avatarIndex: _avatarIndex,
      ),
    );
    if (!mounted) return;
    if (error != null) {
      showAppMessage(context, error);
      return;
    }
    showAppMessage(context, 'Profile updated');
    Navigator.pop(context);
  }

  Future<void> _deleteAccount() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete Account'),
        content: const Text('Are you sure you want to delete your account?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete', style: TextStyle(color: AppColors.red)),
          ),
        ],
      ),
    );
    // `mounted` check: the screen might be gone after the await.
    if (confirmed != true || !mounted) return;

    // UI phase: no server account exists yet, so we only clear local data.
    await context.read<LibraryCubit>().clear();
    if (!mounted) return;
    Navigator.pushNamedAndRemoveUntil(context, AppRoutes.login, (_) => false);
  }

  @override
  Widget build(BuildContext context) {
    final avatarSize =
        (MediaQuery.sizeOf(context).width * 150 / AppDimens.designWidth).clamp(
          110.0,
          170.0,
        );

    return Scaffold(
      appBar: const CustomAppBar(title: 'Pick Avatar'),
      body: SafeArea(
        top: false,
        child: Form(
          key: _formKey,
          child: Column(
            children: [
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(AppDimens.screenPadding),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Center(
                        child: Semantics(
                          button: true,
                          label: 'Change avatar',
                          child: GestureDetector(
                            onTap: _pickAvatar,
                            child: AvatarCircle(
                              imagePath: AppAssets.avatars[_avatarIndex],
                              size: avatarSize,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 36),
                      AppTextField(
                        hint: 'Name',
                        prefixIcon: Icons.person,
                        controller: _name,
                        validator: Validators.name,
                      ),
                      const SizedBox(height: AppDimens.fieldGap),
                      AppTextField(
                        hint: 'Phone Number',
                        prefixIcon: Icons.phone,
                        controller: _phone,
                        keyboardType: TextInputType.phone,
                        textInputAction: TextInputAction.done,
                        validator: Validators.phone,
                      ),
                      const SizedBox(height: 16),
                      Align(
                        alignment: Alignment.centerLeft,
                        child: TextButton(
                          onPressed: () => Navigator.pushNamed(
                            context,
                            AppRoutes.forgetPassword,
                          ),
                          child: const Text(
                            'Reset Password',
                            style: TextStyle(
                              color: AppColors.white,
                              fontSize: 20,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              // Buttons pinned to the bottom (Figma).
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                child: Column(
                  children: [
                    AppButton(
                      text: 'Delete Account',
                      backgroundColor: AppColors.red,
                      textColor: AppColors.white,
                      onPressed: _deleteAccount,
                    ),
                    const SizedBox(height: 16),
                    AppButton(text: 'Update Data', onPressed: _updateData),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
