import 'package:flutter/material.dart';

import 'package:movie/core/constants/app_assets.dart';
import 'package:movie/core/constants/app_colors.dart';
import 'package:movie/core/constants/app_dimens.dart';
import 'package:movie/features/profile/domain/entities/user_profile.dart';
import 'package:movie/core/widgets/app_button.dart';
import 'package:movie/core/widgets/avatar_circle.dart';

/// Top block of Profile: avatar + name, Wish List / History counters and the
/// Edit Profile (gold) + Exit (red) buttons.
class ProfileHeader extends StatelessWidget {
  const ProfileHeader({
    super.key,
    required this.user,
    required this.watchListCount,
    required this.historyCount,
    required this.onEditProfile,
    required this.onExit,
  });

  final UserProfile user;
  final int watchListCount;
  final int historyCount;
  final VoidCallback onEditProfile;
  final VoidCallback onExit;

  @override
  Widget build(BuildContext context) {
    final avatarSize =
        (MediaQuery.sizeOf(context).width * 118 / AppDimens.designWidth).clamp(
          84.0,
          130.0,
        );

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 24, 16, 16),
      child: Column(
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Column(
                children: [
                  AvatarCircle(
                    imagePath: AppAssets.avatars[user.avatarIndex],
                    size: avatarSize,
                  ),
                  const SizedBox(height: 12),
                  SizedBox(
                    width: avatarSize + 24,
                    child: Text(
                      user.name,
                      textAlign: TextAlign.center,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ],
              ),
              Expanded(
                child: _Counter(count: watchListCount, label: 'Wish List'),
              ),
              Expanded(
                child: _Counter(count: historyCount, label: 'History'),
              ),
            ],
          ),
          const SizedBox(height: 24),
          Row(
            children: [
              Expanded(
                flex: 253,
                child: AppButton(
                  text: 'Edit Profile',
                  onPressed: onEditProfile,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                flex: 135,
                child: AppButton(
                  text: 'Exit',
                  backgroundColor: AppColors.red,
                  textColor: AppColors.white,
                  icon: const Icon(Icons.logout, color: AppColors.white),
                  onPressed: onExit,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Counter extends StatelessWidget {
  const _Counter({required this.count, required this.label});

  final int count;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 24),
      child: Column(
        children: [
          Text(
            '$count',
            style: const TextStyle(fontSize: 36, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 4),
          Text(
            label,
            style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
          ),
        ],
      ),
    );
  }
}
